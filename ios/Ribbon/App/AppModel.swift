import Foundation
import SwiftUI
import RibbonCore

// The app's one store. Local-first: every mutation lands in AppState and is
// persisted; a remote backend (when configured and signed in) syncs the
// same objects later. Cold start renders from this state instantly — no
// splash, no skeleton (§05).

/// Someone you have blocked, by the name you knew them by (A72).
struct BlockedPerson: Identifiable, Hashable {
    let id: UUID
    let name: String
}

/// The join a tapped invite link is waiting to run (S16).
struct PendingInvite: Identifiable, Equatable {
    let token: UUID
    var id: UUID { token }
}

/// The latest word on where somebody in the book is reading, as this phone
/// heard it. In memory only, and only for as long as they are here.
struct HeardReading {
    var book: String
    /// Which of their phones it came from — the one a follow sticks to.
    var source: String
    var report: ReadingReport
    /// Made from their presence, because their app is too old to say
    /// more: a verse, and always a scroll behind.
    var fromPresence: Bool
    /// Where each of their phones last said it was, so that one resting
    /// still somewhere else is not taken for news.
    var lastSaid: [String: ReadingPoint]
    /// The version on their page, and the original word under their line
    /// counted in `wordsSource` (A60): what lets a page in another version
    /// go to the same words rather than the same share of the verse. Nil
    /// from a build that does not say, and from presence.
    var translation: TranslationID? = nil
    var word: Int? = nil
    var wordsSource: String? = nil
    /// Whose hand their page is in (A82). Nil from a build that doesn't say.
    var lead: PageLead? = nil
}

@MainActor
@Observable
final class AppModel {
    private(set) var state: AppState
    let store: LocalStore
    let scripture = ScriptureStore.shared
    /// The Hebrew, Aramaic and Greek under the English, and each
    /// version's links to them (A60).
    let original = OriginalStore.shared
    let presence: PresenceService
    /// The backend, when configured (SupabaseConfig.remoteEnabled). Nil
    /// means fully local — every remote call below is best-effort and
    /// nothing blocks reading.
    private(set) var remote: RemoteSync?
    /// Set by an opened invite link; RootView and onboarding watch it.
    var pendingInvite: PendingInvite?
    /// Where a tapped notification wants to land (S19). RootView takes it
    /// and clears it.
    var pendingDestination: Destination?
    /// The room on screen right now, or nil while the app is away — the
    /// third gate on a notification: a phone in your hand is not told what
    /// it is showing you.
    var visibleRoomID: UUID?

    /// Whether the phone has a way out. Read by the fire, which dims.
    private let connectivity = Connectivity()
    var isOnline: Bool { connectivity.online }

    /// Who is in the book right now (empty means the form is absent).
    private(set) var presentPeople: [PresentPerson] = []
    /// Per-session only (§4.2): read quietly is never remembered across
    /// launches — slipping in invisibly is a choice made each time.
    var readingQuietly = false
    /// The person being followed, if any.
    var followingPersonID: UUID?
    /// Somebody to follow into a book about to open over this one: the page
    /// opening takes it, and the one going lets its own follow go (A81).
    var followingInto: UUID?
    /// Where each person present last said their reading line was (§4.2)
    /// — read by the follow's own loop, never by a view, so a report
    /// arriving redraws nothing.
    @ObservationIgnored private var readingHeard: [UUID: HeardReading] = [:]
    /// Everyone who has sent a reading line this session. For anyone not
    /// here, presence is all their app says, and a follow makes do with it.
    @ObservationIgnored private var speaksReading: Set<UUID> = []
    /// Counts the times the room's line has opened with a book on screen,
    /// so the page can say again where it is.
    private(set) var channelOpens = 0

    /// A light cloth is under the clock (I48), so the clock is drawn dark.
    var clothUnderClock = false
    /// What a page over all of it (the way in, the round, catching up) has
    /// under the clock, while it is up.
    var clockOver: Bool?
    /// A book asked for from a page pushed over the four places: the root
    /// opens it, and the pages go from under it.
    var pendingBook: Reading?
    /// The licensed chapters quoted in Saved, once read off the disk.
    @ObservationIgnored var quotedChapters: [String: ScriptureChapter] = [:]

    /// Portraits cache (person id → image).
    private var portraits: [UUID: UIImage] = [:]
    /// Each portrait's colour, worked out once per image (I47).
    @ObservationIgnored private var portraitTints: [UUID: (image: ObjectIdentifier, tint: Color)] = [:]

#if DEBUG
    /// Somebody in the book, for a picture of the app (`SampleRoom`).
    func pretend(present people: [PresentPerson]) {
        presentPeople = people
        pretending = true
    }
    private var pretending = false

    /// Maya scrolls from the page you are on into the next chapter, as her
    /// phone would say it, and this page goes with her or it doesn't.
    func pretendTheyScroll() async {
        guard let them = presentPeople.first else { return }
        followingPersonID = them.id
        try? await Task.sleep(for: .seconds(0.5))
        let places = [(2, 5), (2, 8), (2, 11), (2, 14), (2, 17), (2, 20), (2, 23), (3, 2), (3, 5), (3, 9)]
        for (index, place) in places.enumerated() {
            heardReading(
                them.id, source: "sample", book: "RUT",
                report: ReadingReport(
                    at: ReadingPoint(chapter: place.0, verse: place.1), settled: index == places.count - 1,
                    received: Date()),
                translation: nil, word: nil, wordsSource: nil, lead: PageLead(turn: 2, by: them.id))
            try? await Task.sleep(for: .milliseconds(250))
        }
    }
#endif

    init(state: AppState, store: LocalStore, presence: PresenceService) {
        self.state = state
        self.store = store
        self.presence = presence
        self.hadAPersonBeforeThisLaunch = state.me != nil
    }

    static func load() async -> AppModel {
        await load(forBackgroundPull: false)
    }

    /// `forBackgroundPull` is a wake while the app is away (S19): the store
    /// and the account, and nothing that needs a screen — no faces, no
    /// channel, no listeners.
    static func load(forBackgroundPull: Bool) async -> AppModel {
        let store = LocalStore()
        let state = await store.load()
        // The backend comes first: the room's live channel authenticates with
        // the account's own token, so it cannot be built before there is an
        // account to ask.
        let remote = SupabaseConfig.remoteEnabled ? await RemoteSync.restore() : nil
        let presence: PresenceService
        if let remote {
            presence = RoomChannel(accessToken: { [weak remote] in
                guard let remote else { return nil }
                return await remote.realtimeToken()
            })
        } else {
            presence = LocalPresenceService()
        }
        let model = AppModel(state: state, store: store, presence: presence)
        model.remote = remote
        // A phone signed in before the account was written down (A83).
        model.state.accountID = PhoneHolder.account(
            recorded: state.accountID, signedInAs: remote?.userID,
            me: state.me?.id, hasSynced: state.notifiedThrough != nil)
        if forBackgroundPull {
            // What the merge may post depends on this; stale, it posts
            // nothing and the watermark moves past the rows anyway.
            await Notifications.refreshAllowed()
            return model
        }
        await model.loadPortraits()
        model.startListeningToPresence()
        // Started, not waited for. Opening the room's socket needs the
        // account's token, and `realtimeToken()` refreshes an expired one
        // over the network — a round trip with no bound the launch can
        // afford. Awaited here it gated the whole of `load()`, and the app
        // shows nothing but the launch mark until `load()` returns, so a
        // slow or unreachable backend held the first frame until the system
        // gave up on the launch and killed the app without a word.
        //
        // Nothing here needs it: the listener above is already attached, so
        // the roster arrives whenever the socket does, and the room renders
        // from local state regardless (§6.10). Same shape as the auth
        // question below.
        Task { await model.openRoomChannel() }
        await Notifications.refreshAllowed()
        NotificationRouter.shared.deliver = { [weak model] destination in
            model?.pendingDestination = destination
            model?.sentFromOutside()
        }
        // The token arrives from APNs whenever it likes; each arrival is
        // another registration, with everything else this phone holds.
        Push.tokenChanged = { [weak model] in
            Task { await model?.registerForPush() }
        }
        Task { await remote?.learnWhatAuthOffers() }
        if remote?.isSignedIn == true { RoomWatch.start() }
        Task { await model.registerForPush() }
        return model
    }

    private func startListeningToPresence() {
        Task { [weak self] in
            guard let self else { return }
            for await event in self.presence.events {
                switch event {
                case .roster(let people):
                    self.someoneOpenedTheBook(people)
                    self.presentPeople = people
                    self.heardPresence(people)
                    // Only a roster heard with the room on screen is the
                    // truth: the one a closing socket sends on its way out
                    // is empty because the line is, not because the book is.
                    if let room = self.currentRoom, self.visibleRoomID == room.id {
                        LiveReading.reconcile(room: room.id, present: Set(people.map(\.id)))
                    }
                case .thinkingOfYou(let fromName):
                    self.thinkingOfYouArrived(fromName)
                case .roomChanged(let roomID):
                    self.roomChangedRemotely(roomID)
                case .rowChanged(let roomID, let change):
                    self.rowChangedRemotely(change, in: roomID)
                case .listening(let personID, let place):
                    self.listeningHeard[personID] = place.map { (at: $0, said: Date()) }
                case .turns(let personID, let turns):
                    self.turnsHeard[personID] = turns.map { (turns: $0, said: Date()) }
                case .reading(let personID, let source, let book, let report, let translation, let word, let wordsSource, let lead):
                    self.heardReading(
                        personID, source: source, book: book, report: report,
                        translation: translation, word: word, wordsSource: wordsSource, lead: lead)
                }
            }
        }
    }

    // MARK: - Where the people you might follow are reading (§4.2)

    /// The room's reading of the book somebody has open. A room can have
    /// many books open at once, and theirs is not always the one you last
    /// read. Nil when their phone says no place, or this one hasn't heard
    /// of the book yet.
    func reading(with person: PresentPerson, in room: Room) -> Reading? {
        guard let there = person.position else { return nil }
        return openReadings(in: room).first { $0.bookID == there.bookID }
    }

    /// They follow you: your scroll is already theirs.
    func isWithMe(_ person: PresentPerson) -> Bool {
        guard let me = me?.id else { return false }
        return person.followingPersonID == me
    }

    /// What this phone last heard about where someone is reading.
    func heard(from personID: UUID) -> HeardReading? {
        readingHeard[personID]
    }

    /// Whether their phone has sent its line this session (A58).
    func speaksReading(_ personID: UUID) -> Bool {
        speaksReading.contains(personID)
    }

    /// A reading line arrived. One person can have the book open on two
    /// phones, and a follow sticks to one of them: whichever last said
    /// something new — a different place, or a scroll under way. A phone
    /// saying again where it is resting is news only if it is the one
    /// being followed; an iPad left open on chapter 3 does not pull the
    /// page back from chapter 6 every twenty seconds.
    private func heardReading(
        _ personID: UUID, source: String, book: String, report: ReadingReport,
        translation: TranslationID?, word: Int?, wordsSource: String?, lead: PageLead?
    ) {
        speaksReading.insert(personID)
        let current = readingHeard[personID]
        var lastSaid = current?.lastSaid ?? [:]
        let before = lastSaid[source]
        lastSaid[source] = report.at
        let isRepeat = report.settled && PagePoint.same(report.at, before)
        if let current, !current.fromPresence, current.source != source, isRepeat {
            readingHeard[personID]?.lastSaid = lastSaid
            return
        }
        readingHeard[personID] = HeardReading(
            book: book, source: source, report: report, fromPresence: false, lastSaid: lastSaid,
            translation: translation, word: word, wordsSource: wordsSource, lead: lead)
    }

    /// The roster arrived. Whoever has left takes what was heard about
    /// them with them. For anyone whose app says nothing finer, a place
    /// that has genuinely changed becomes a report of its own — the verse,
    /// at its first line. A roster rebuilt by a reconnect says the same
    /// places again, and is not news.
    ///
    /// Reading quietly, nobody can see you follow, so nobody sends you
    /// their line (Law 3): a quiet follower follows at presence's
    /// precision — the line of someone another follower is keeping sent,
    /// while it keeps coming, and their presence once it stops.
    /// Whose book is being read aloud, and the verse it has come to (A77).
    private(set) var listeningHeard: [UUID: (at: VerseAddress, said: Date)] = [:]

    /// Somebody listening to this book now, that you could listen with.
    func listening(to bookID: String) -> (person: UUID, at: VerseAddress)? {
        listeningHeard
            .filter { $0.value.at.bookID == bookID && Date().timeIntervalSince($0.value.said) < 90 }
            .max { $0.value.said < $1.value.said }
            .map { (person: $0.key, at: $0.value.at) }
    }

    /// Yours has come to a verse, or stopped. Reading quietly says nothing.
    func sayListening(at verse: VerseAddress?) {
        guard !readingQuietly else { return }
        Task { await presence.sendListening(at: verse) }
    }

    /// The chapters being read in turns on other phones, as each last said
    /// (A80). A phone in one says it again every twenty seconds.
    private(set) var turnsHeard: [UUID: (turns: ReadingTurns, said: Date)] = [:]

    private func freshTurns() -> [UUID: ReadingTurns] {
        turnsHeard.filter { Date().timeIntervalSince($0.value.said) < 60 }.mapValues { $0.turns }
    }

    /// Whoever has this same reading open on a phone of their own.
    func inTurns(_ id: UUID) -> Set<UUID> {
        Set(freshTurns().filter { $0.value.id == id }.keys)
    }

    /// A reading in turns that somebody has you down for.
    func turnsOffered(in bookID: String) -> (person: UUID, turns: ReadingTurns)? {
        guard let me = me?.id else { return nil }
        return freshTurns()
            .filter { $0.value.bookID == bookID && $0.value.people.contains(me) }
            .max { $0.value.step < $1.value.step }
            .map { (person: $0.key, turns: $0.value) }
    }

    /// What yours should give way to: the same reading further on, or, while
    /// nobody has joined yours, the one somebody else started just as you did.
    func turns(after mine: ReadingTurns) -> ReadingTurns? {
        let alone = inTurns(mine.id).isEmpty
        return freshTurns().values
            .filter { mine.yields(to: $0) && $0.bookID == mine.bookID }
            .filter { $0.id == mine.id || (alone && Set($0.people) == Set(mine.people)) }
            .max { $0.step < $1.step }
    }

    /// Yours has changed, or you have left it. Reading quietly says nothing.
    func sayTurns(_ turns: ReadingTurns?) {
        guard !readingQuietly else { return }
        Task { await presence.sendTurns(turns) }
    }

    private func heardPresence(_ people: [PresentPerson]) {
        listeningHeard = listeningHeard.filter { heard in people.contains { $0.id == heard.key } }
        turnsHeard = turnsHeard.filter { heard in people.contains { $0.id == heard.key } }
        let here = Set(people.map(\.id))
        readingHeard = readingHeard.filter { here.contains($0.key) }
        let now = Date()
        for person in people {
            guard let position = person.position else { continue }
            let heard = readingHeard[person.id]
            if speaksReading.contains(person.id) {
                let lineHasStopped = heard.map {
                    $0.fromPresence || now.timeIntervalSince($0.report.received) > 45
                } ?? true
                guard readingQuietly, lineHasStopped else { continue }
            }
            if let heard, heard.fromPresence, heard.book == position.bookID,
               heard.report.at.chapter == position.chapter, heard.report.at.verse == position.verse {
                continue
            }
            readingHeard[person.id] = HeardReading(
                book: position.bookID, source: "",
                report: ReadingReport(
                    at: ReadingPoint(chapter: position.chapter, verse: position.verse, part: 0),
                    settled: true, received: now),
                fromPresence: true, lastSaid: [:])
        }
    }

    /// Another room, or nobody signed in: nothing heard is about anyone
    /// here any more.
    private func forgetWhereTheyRead() {
        readingHeard = [:]
    }

    // MARK: - What presence tells the phone (S19)

    /// Who was in the book at the last roster, so an arrival is a
    /// difference and not a roster.
    private var wasReading: Set<UUID> = []
    /// The first roster after a connect or a room change is a baseline,
    /// not an arrival: the people in it were already reading before this
    /// phone was listening.
    private var haveARoster = false
    /// The line was put down for the app going away. The suspend's own
    /// empty roster lands as a baseline, so the roster that greets the
    /// line's return would otherwise count everyone already reading as an
    /// arrival — and, if the app has gone again within its grace, say so.
    private var lineWasPutDown = false

    /// "When they open the book" (§10.3): from the roster, and only while
    /// the room's channel is up — while this phone is in the room, or has
    /// left it within the channel's short grace. The switch is off by
    /// default, per room, because it is the killer feature for couples and
    /// the creepiest one for a study.
    private func someoneOpenedTheBook(_ people: [PresentPerson]) {
        let now = Set(people.map(\.id))
        let arrived = now.subtracting(wasReading)
        wasReading = now
        guard haveARoster else {
            haveARoster = true
            return
        }
        guard !arrived.isEmpty, let room = currentRoom, let reading = openReading(in: room),
              let book = Bible.book(id: reading.bookID)?.name
        else { return }
        let me = state.me?.id
        guard let newcomer = arrived.first(where: { $0 != me }), let name = person(newcomer)?.name else { return }
        // While the server is delivering, it says this — to this phone and to
        // every other one — and saying it here too would be saying it twice.
        guard !Push.delivering, Notifications.shouldPost(
            kind: .inTheBook, roomID: room.id, prefs: notificationPrefs(for: room),
            settings: state.settings, visibleRoomID: visibleRoomID)
        else { return }
        Notifications.post(
            id: Notifications.id(roomID: room.id, kind: .inTheBook), kind: .inTheBook,
            line: Copy.notifReading(firstName(name), book), to: .room(roomID: room.id))
    }

    /// Thinking of you (§4.3): a touch first, and only then a name. In
    /// quiet hours the touch still arrives — silently — because it is a
    /// touch, not a sentence (S19); the name does not.
    private func thinkingOfYouArrived(_ fromName: String) {
        guard let room = currentRoom, notificationPrefs(for: room).thinkingOfYou else { return }
        Haptics.shared.tapOnTheShoulder()
        // The touch is the socket's to give; the name, while the server is
        // delivering, is the push's.
        guard !state.settings.isQuiet(), !Push.delivering else { return }
        Notifications.post(
            id: Notifications.id(roomID: room.id, kind: .thinkingOfYou), kind: .thinkingOfYou,
            line: Copy.notifThinkingOfYou(firstName(fromName)), to: .room(roomID: room.id))
    }

    // MARK: - The room's live line (§4.2)

    /// A pull the socket asked for, coalesced. Several people leaving notes
    /// at once is one catch-up, not five; and the short wait lets a burst
    /// (a join, then the joiner's profile, then their membership) land as
    /// one arrival rather than three half-built ones.
    private var catchUpTask: Task<Void, Never>?

    private func roomChangedRemotely(_ roomID: UUID) {
        guard roomID == currentRoom?.id else { return }
        catchUpTask?.cancel()
        catchUpTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, let self else { return }
            self.catchUpTask = nil
            await self.refreshFromRemote()
        }
    }

    // MARK: A mark or a note, the moment it is written (A76)

    /// What has landed or gone since each pull set out, so that a pull
    /// answering with the room as it was cannot undo it.
    @ObservationIgnored private var liveRows = LiveRows()
    /// Rows the database has named and this phone has not asked for yet.
    @ObservationIgnored private var rowsToAskFor: Set<RowChange> = []
    @ObservationIgnored private var rowTask: Task<Void, Never>?

    /// One row, asked for by itself. The whole-room pull is a dozen requests
    /// one after another; this is one, so a mark is on the page about as
    /// soon as it is made.
    private func rowChangedRemotely(_ change: RowChange, in roomID: UUID) {
        guard roomID == currentRoom?.id else { return }
        let held = switch change.table {
        case .highlights: state.highlights.contains { $0.id == change.row }
        case .notes: state.notes.contains { $0.id == change.row }
        }
        guard change.isNews(held: held, busy: rowTask != nil) else { return }
        rowsToAskFor.insert(change)
        guard rowTask == nil else { return }
        rowTask = Task { [weak self] in
            // Whatever is named while one ask is out goes in the next.
            while let self, !self.rowsToAskFor.isEmpty {
                let asking = self.rowsToAskFor
                self.rowsToAskFor = []
                await self.askFor(asking, in: roomID)
            }
            self?.rowTask = nil
        }
    }

    private func askFor(_ changes: Set<RowChange>, in roomID: UUID) async {
        guard let remote, remote.isSignedIn else { return }
        let markIDs = Set(changes.filter { $0.table == .highlights }.map(\.row))
        let noteIDs = Set(changes.filter { $0.table == .notes }.map(\.row))
        guard let marks = try? await remote.highlights(ids: markIDs),
              let notes = try? await remote.notes(ids: noteIDs)
        else {
            // The network would not say. The whole-room pull asks again.
            roomChangedRemotely(roomID)
            return
        }
        // A row in a book this phone has not heard of yet comes with the
        // book, in the whole-room pull.
        let books = Set(state.readings.map(\.id))
        if marks.contains(where: { !books.contains($0.readingId) })
            || notes.contains(where: { !books.contains($0.readingId) }) {
            roomChangedRemotely(roomID)
        }
        let before = state
        for row in marks where books.contains(row.readingId) && !pendingHighlightDeletes.contains(row.id) {
            liveRows.landed(row.id)
            land(row)
        }
        for row in notes where books.contains(row.readingId) && pendingNoteDeletes[row.id] == nil {
            liveRows.landed(row.id)
            land(row)
        }
        // Asked for and not there: taken back.
        let marksGone = markIDs.subtracting(marks.map(\.id)).subtracting(pendingHighlightPushes)
        let stillGoingUp = pendingNotePushes
        let notesGone = noteIDs.subtracting(notes.map(\.id)).subtracting(stillGoingUp)
        marksGone.union(notesGone).forEach { liveRows.gone($0) }
        state.highlights.removeAll { marksGone.contains($0.id) }
        forgetNotes(state.notes.filter { notesGone.contains($0.id) && !$0.isPending })
        // Told here, because the pull that follows will find these already
        // on the phone and take them for old news.
        let arrived = arrivals(before: before, after: state)
        if state.notifiedThrough != nil {
            state.notifiedThrough = Self.newestRow(in: state) ?? state.notifiedThrough
        }
        persist()
        announce(arrived)
    }

    /// Open — or move — the room's channel. Safe to call whenever the room,
    /// the person or the account changes; it is a no-op when the channel is
    /// already where it should be.
    func openRoomChannel() async {
        guard let room = currentRoom, let me = state.me, isSignedIn else {
            forgetWhereTheyRead()
            await presence.disconnect()
            return
        }
        if lineWasPutDown {
            // What the room says on the line's return is a baseline, as a
            // connect's first roster is.
            lineWasPutDown = false
            wasReading = []
            haveARoster = false
        }
        await presence.connect(roomID: room.id, person: me)
        // The line is back with the book still open: the page says again
        // where it is. It keeps its own announcement through a suspend,
        // and this is the belt to that — here, and not at the scene
        // change, which runs before the channel has reopened.
        if bookOnScreen != nil { channelOpens += 1 }
    }

    /// The app has been away for the whole of its grace. The socket goes: a
    /// phone in a pocket is not present, and saying otherwise is the one lie
    /// presence must never tell (§4.2). What it was saying is kept, for
    /// when the app comes back.
    func closeRoomChannel() async {
        catchUpTask?.cancel()
        catchUpTask = nil
        // The roster that greets the line's return is a baseline again.
        lineWasPutDown = true
        await presence.suspend()
    }

    /// "Backgrounding the app removes them after a short grace so a glance
    /// at a text message doesn't read as leaving" (§4.2). The line stays up
    /// for fifteen seconds on a background task, and comes down only if
    /// the app has not come back by then.
    private var awayTask: Task<Void, Never>?
    private var awayGrace: UIBackgroundTaskIdentifier = .invalid
    private static let awayFor: Duration = .seconds(15)

    func wentAway() {
        awayTask?.cancel()
        if awayGrace == .invalid {
            awayGrace = UIApplication.shared.beginBackgroundTask(withName: "Ribbon.presence") { [weak self] in
                // The system wants its time back first: the line goes now.
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.leaveNow()
                }
            }
        }
        awayTask = Task { [weak self] in
            try? await Task.sleep(for: AppModel.awayFor)
            guard !Task.isCancelled, let self else { return }
            self.awayTask = nil
            await self.closeRoomChannel()
            self.endAwayGrace()
        }
    }

    /// Back inside the grace: nothing was closed, and nothing needs to be.
    func cameBack() {
        awayTask?.cancel()
        awayTask = nil
        endAwayGrace()
    }

    private func leaveNow() {
        awayTask?.cancel()
        awayTask = nil
        Task { await closeRoomChannel() }
        endAwayGrace()
    }

    private func endAwayGrace() {
        guard awayGrace != .invalid else { return }
        UIApplication.shared.endBackgroundTask(awayGrace)
        awayGrace = .invalid
    }

    /// Something this device changed that the room renders from. The other
    /// phones hear about it now rather than at their next foreground.
    ///
    /// Every remote write the *room* renders from goes through here, so a
    /// new kind of content cannot quietly forget to be live. Positions and
    /// note-founds deliberately do not: a position is already carried by
    /// presence, several times a minute, and who found a note is the one
    /// thing the room is never told (§6.3).
    private func pushing(_ work: @escaping @MainActor () async -> Void) {
        Task { [weak self] in
            await work()
            await self?.presence.announceChange()
        }
    }

    private func persist() {
        let snapshot = state
        Task.detached(priority: .utility) { [store] in
            await store.save(snapshot)
        }
    }

    // MARK: - Me, rooms, membership

    var me: Person? { state.me }
    var isOnboarded: Bool { state.me != nil && currentRoom != nil }

    var currentRoom: Room? {
        state.rooms.first { $0.id == state.currentRoomID } ?? state.rooms.first
    }

    func person(_ id: UUID) -> Person? {
        id == state.me?.id ? state.me : state.people[id]
    }

    func portrait(_ id: UUID) -> UIImage? { portraits[id] }

    /// The colour of someone's portrait (I47): the one that stands out in
    /// it, lifted and quietened until it reads on the dark room — light,
    /// never loud. Nil with no portrait.
    func portraitTint(_ id: UUID) -> Color? {
        guard let image = portraits[id] else { return nil }
        let key = ObjectIdentifier(image)
        if let cached = portraitTints[id], cached.image == key { return cached.tint }
        guard let tint = PortraitTint.of(image) else { return nil }
        portraitTints[id] = (key, tint)
        return tint
    }

    /// What your name is written in (I47), as you chose it.
    var nameColour: NameColour { state.nameColour }

    /// Your name's colour in the room's greeting and on You: your picture's
    /// own, unless you chose another. Nil is the page's ivory — chosen, or
    /// your picture's with no picture to take it from.
    var nameTint: Color? {
        switch state.nameColour {
        case .picture: state.me.flatMap { portraitTint($0.id) }
        case .ivory: nil
        case .ink(let ink): ink.color
        }
    }

    func chooseNameColour(_ colour: NameColour) {
        state.nameColour = colour
        persist()
    }

    func room(_ id: UUID) -> Room? {
        state.rooms.first { $0.id == id }
    }

    func room(of reading: Reading) -> Room? {
        room(reading.roomID)
    }

    func members(of room: Room) -> [Membership] {
        state.memberships
            .filter { $0.roomID == room.id }
            .sorted { $0.joinedAt < $1.joinedAt }
    }

    func membership(of personID: UUID, in roomID: UUID) -> Membership? {
        state.memberships.first { $0.roomID == roomID && $0.personID == personID }
    }

    func myMembership(in room: Room) -> Membership? {
        guard let me = state.me else { return nil }
        return membership(of: me.id, in: room.id)
    }

    /// Ink semantics (§4.5): a room of two draws from the whole palette
    /// freely; at three or more, ink is identity.
    func inkIsIdentity(in room: Room) -> Bool {
        members(of: room).count >= 3
    }

    /// The colour of somebody's ribbon in a room (I48). Their ink, where
    /// they have one; and where they have not picked, one of the inks nobody
    /// here has, given out in the order people joined, so that every phone
    /// in the room gives them the same.
    func ribbonInk(of personID: UUID, in room: Room) -> Ink {
        let members = members(of: room)
        if let picked = members.first(where: { $0.personID == personID })?.ink { return picked }
        var left = [Ink.indigo, .rose, .jade, .ochre, .iris, .clay, .teal, .plum, .sky, .moss, .crimson, .bronze]
        left.removeAll { ink in members.contains { $0.ink == ink } }
        for member in members where member.ink == nil {
            guard !left.isEmpty else { break }
            let ink = left.removeFirst()
            if member.personID == personID { return ink }
        }
        return .indigo
    }

    /// A room, said as a person would say it (I48): "You and Maya", its own
    /// name when it has one, and, for a room nobody has joined yet, only
    /// what it is.
    func spokenName(of room: Room) -> String {
        if let name = room.name, !name.isEmpty { return name }
        let others = members(of: room)
            .filter { $0.personID != state.me?.id }
            .compactMap { person($0.personID).map { firstName($0.name) } }
        return others.isEmpty ? Copy.yourReading : Copy.youAnd(others)
    }

    /// The display name of a room: its own, or the members' first names.
    func displayName(of room: Room) -> String {
        if let name = room.name, !name.isEmpty { return name }
        let names = members(of: room).compactMap { person($0.personID)?.name.split(separator: " ").first }
        if names.isEmpty { return Copy.yourRoom }
        return names.joined(separator: " & ")
    }

    // MARK: - Onboarding & rooms

    /// `startRoom: false` is the joiner's path (S16): the person exists
    /// first, the room they land in is the one the invite names.
    func completeOnboarding(name: String, portraitData: Data?, startRoom: Bool = true) async {
        // A person exists once, ever: re-running the thread must never
        // mint a second identity and orphan what the first one left.
        if state.me != nil {
            updateMe(name: name)
            if let portraitData {
                await setPortrait(portraitData)
            }
            if startRoom, currentRoom == nil {
                createRoom(named: nil)
            }
            return
        }
        // The Keychain outlives the app: after a reinstall the session is
        // already signed in while local state is empty. The person must
        // then be the account — a random id here would fail every RLS
        // check and orphan the account's rooms.
        let personID = remote?.userID ?? UUID()
        var portraitPath: String?
        if let portraitData {
            portraitPath = try? await store.writePortrait(portraitData, personID: personID)
            if let image = UIImage(data: portraitData) { portraits[personID] = image }
        }
        let person = Person(id: personID, name: name, portraitPath: portraitPath, translation: .bsb)
        state.me = person
        persist()
        if isSignedIn {
            // Reinstall: the account's rooms and profile come back —
            // before any fresh room is minted, so an account that already
            // has rooms doesn't gain an empty stray one.
            await reconcileOwnProfile()
            await refreshFromRemote()
            await pushLocalGraph()
        }
        if startRoom, currentRoom == nil {
            createRoom(named: nil)
        }
        persist()
    }

    @discardableResult
    func createRoom(named name: String?) -> Room {
        guard let me = state.me else { fatalError("room before person") }
        let room = Room(name: name, createdAt: Date(), translation: me.translation)
        state.rooms.append(room)
        state.memberships.append(Membership(roomID: room.id, personID: me.id, joinedAt: Date()))
        state.currentRoomID = room.id
        persist()
        return room
    }

    func switchRoom(to roomID: UUID) {
        state.currentRoomID = roomID
        state.newlyIn.removeAll { $0 == roomID }
        followingPersonID = nil
        presentPeople = []
        forgetWhereTheyRead()
        wasReading = []
        haveARoster = false
        if visibleRoomID != nil { visibleRoomID = roomID }
        persist()
        Task { [weak self] in await self?.openRoomChannel() }
    }

    /// The words on the page: your own version, open book or finished
    /// (A60, reversing A42). A mark follows its original words into every
    /// version, so the room no longer has to read one. The room's version
    /// is only a fallback for a phone that does not know you yet.
    func words(room: Room?) -> TranslationID {
        TranslationChoice.page(me: state.me, room: room)
    }

    /// Pushes everything the backend needs for an invite link to resolve:
    /// the creator's profile, the room, their membership, and the invite itself.
    func pushInvite(_ invite: Invite, for room: Room) async throws {
        guard let remote, remote.isSignedIn, let me = state.me else { return }
        var portraitData: Data?
        if let path = me.portraitPath {
            portraitData = try? Data(contentsOf: await store.portraitFileURL(path))
        }
        try await remote.push(profile: me, portraitData: portraitData)
        try await remote.push(room: room)
        if let membership = myMembership(in: room) {
            try await remote.push(membership: membership)
        }
        // The door before the link (A79): a group's link that arrived first
        // would seat whoever used it.
        try await sayDoor(of: room.id, on: remote)
        // Only ever my own. `invites_update` is the creator's, so pushing a
        // link somebody else minted is a 403 — and pointless besides: it is
        // here because the pull brought it back from the row it already has.
        guard invite.createdBy == me.id else { return }
        try await remote.push(invite: invite)
    }

    /// The push, and the memory of whether it landed (A37): an invite the
    /// backend has not acknowledged is kept out of merge's prune, across
    /// launches, because the link may already be in somebody's thread.
    private func pushInviteIfNeeded(_ invite: Invite, for room: Room) async {
        do {
            try await pushInvite(invite, for: room)
            state.invitesNotYetPushed.remove(invite.id)
            persist()
        } catch {
            print("[AppModel] pushInvite failed for room \(room.id): \(error)")
        }
    }

    /// The share sheet was opened on this invite: it has left the phone.
    /// Minting is not sending, and "The invite is still out" is about a
    /// link that was handed out (S15).
    func inviteWasHandedOut(_ invite: Invite) {
        guard !state.invitesHandedOut.contains(invite.id) else { return }
        state.invitesHandedOut.insert(invite.id)
        persist()
    }

    /// A live invite somebody could still arrive on: one that has not
    /// expired, and that either somebody else minted or this phone actually
    /// sent.
    func hasLiveInvite(_ room: Room, now: Date = Date()) -> Bool {
        let me = state.me?.id
        return state.invites.contains { invite in
            invite.roomID == room.id && invite.expiresAt > now
                && (invite.createdBy != me || state.invitesHandedOut.contains(invite.id))
        }
    }

    /// Whether the hearth should keep a seat open (ledger A48): a room of
    /// one always expects somebody; a fuller room only while a link is out.
    func somebodyIsExpected(_ room: Room, now: Date = Date()) -> Bool {
        if room.isPaused || isFull(room) { return false }
        if members(of: room).count <= 1 { return true }
        return hasLiveInvite(room, now: now)
    }

    @discardableResult
    func createInvite(for room: Room) -> Invite {
        guard let me = state.me else { fatalError("invite before person") }
        // Reuse a live invite rather than minting link after link — and
        // since the pull now brings a room's invites back, "live" includes
        // the one another member already sent out. A room has one link, not
        // one per phone. Mine first, so the common case never needs anyone
        // else's row.
        let live = state.invites.filter { $0.roomID == room.id && $0.expiresAt > Date() }
        let invite: Invite
        if let existing = live.first(where: { $0.createdBy == me.id }) ?? live.first {
            invite = existing
        } else {
            invite = Invite(roomID: room.id, createdBy: me.id, createdAt: Date())
            state.invites.append(invite)
            persist()
        }
        // The link only works once the backend knows it — push it (and the
        // room, in case this room predates sign-in) whenever it's handed
        // out.
        if let remote, remote.isSignedIn {
            state.invitesNotYetPushed.insert(invite.id)
            persist()
            Task { [weak self] in await self?.pushInviteIfNeeded(invite, for: room) }
        }
        return invite
    }

    func isFull(_ room: Room) -> Bool {
        members(of: room).count >= Room.capacity
    }

    // What this phone said that the backend has not heard yet (ledger A36,
    // A40). Each set lives in `AppState` and is persisted on every change,
    // replayed at the top of `refreshFromRemote`, and read by `merge` so a
    // pull cannot undo what is still on its way. Rooms whose rename or
    // version change hasn't landed: merge() must not let a stale pull
    // revert an edit that was never pushed.
    private var pendingRoomPushes: Set<UUID> {
        get { state.pendingRoomPushes }
        set { state.pendingRoomPushes = newValue; persist() }
    }
    private var pendingNoteDeletes: [UUID: PendingNoteDelete] {
        get { state.pendingNoteDeletes }
        set { state.pendingNoteDeletes = newValue; persist() }
    }
    private var pendingNotePushes: Set<UUID> {
        get { state.pendingNotePushes }
        set { state.pendingNotePushes = newValue; persist() }
    }
    private var pendingReadingDeletes: Set<UUID> {
        get { state.pendingReadingDeletes }
        set { state.pendingReadingDeletes = newValue; persist() }
    }

    private var pendingHighlightDeletes: Set<UUID> {
        get { state.pendingHighlightDeletes }
        set { state.pendingHighlightDeletes = newValue; persist() }
    }
    /// Writes that carry their own row and nothing merge could revert: a
    /// quiet day, a highlight, a card answer, the ribbon. Keyed, so saying
    /// the same thing twice replaces rather than repeats.
    private var unsaid: [UUID: PendingWrite] {
        get { state.unsaid }
        set { state.unsaid = newValue; persist() }
    }

    /// Highlights still on their way up: the prune must not take them.
    private var pendingHighlightPushes: Set<UUID> {
        Set(state.unsaid.values.compactMap { write in
            if case .highlight(let id) = write { return id }
            return nil
        })
    }

    private func sayItAgainIfNeeded(_ key: UUID, _ write: PendingWrite) {
        guard let remote, remote.isSignedIn else { return }
        unsaid[key] = write
        pushing { [weak self] in
            guard let self else { return }
            if (try? await self.perform(write, on: remote)) != nil {
                if case .highlight(let id) = write { self.liveRows.landed(id) }
                self.unsaid.removeValue(forKey: key)
            }
        }
    }

    /// One unsaid write, said. The row is whatever state holds now; a row
    /// that is gone has nothing left to say and counts as said.
    private func perform(_ write: PendingWrite, on remote: RemoteSync) async throws {
        switch write {
        case .quietDay(let id):
            guard let day = state.quietDays.first(where: { $0.id == id }) else { return }
            try await remote.push(quietDay: day)
        case .highlight(let id):
            guard let highlight = state.highlights.first(where: { $0.id == id }) else { return }
            try await remote.push(highlight: highlight)
        case .cardAnswer(let cardID):
            guard let card = state.cards.first(where: { $0.id == cardID }),
                  let me = state.me, let answer = card.answers[me.id]
            else { return }
            try await remote.push(cardAnswer: (cardID: card.id, personID: me.id, body: answer))
            try await remote.push(card: card)
        case .ribbon(let readingID):
            guard let ribbon = state.ribbons.first(where: { $0.readingID == readingID }) else { return }
            try await remote.push(ribbon: ribbon)
        case .beingFound:
            guard let me = state.me else { return }
            try await remote.push(beingFound: state.beingFound, profile: me)
        case .wouldOpen(let membershipID):
            guard let membership = state.memberships.first(where: { $0.id == membershipID }) else { return }
            try await remote.push(wouldOpen: membership.wouldOpen, membership: membership)
        case .exchange(let id):
            guard let exchange = state.exchanges.first(where: { $0.id == id }) else { return }
            try await remote.push(exchange: exchange)
        case .roomLine(let roomID):
            guard let room = state.rooms.first(where: { $0.id == roomID }) else { return }
            try await remote.push(roomLine: room.line, room: room)
        }
    }

    /// Naming a room after the fact (S15's naming half, reachable later).
    func renameRoom(_ room: Room, to name: String?) {
        guard let i = state.rooms.firstIndex(where: { $0.id == room.id }) else { return }
        let trimmed = name?.trimmingCharacters(in: .whitespaces)
        state.rooms[i].name = (trimmed?.isEmpty ?? true) ? nil : trimmed
        persist()
        if let remote, remote.isSignedIn {
            let updated = state.rooms[i]
            pendingRoomPushes.insert(updated.id)
            pushing { [weak self] in
                if (try? await remote.push(room: updated)) != nil {
                    self?.pendingRoomPushes.remove(updated.id)
                }
            }
        }
    }

    /// Leaving (§6.8): one confirmation, plainly worded, no guilt. Notes
    /// default to staying — they were left for the other person.
    func leaveRoom(_ room: Room, keepNotesBehind: Bool) {
        guard let me = state.me else { return }
        let readingIDs = Set(state.readings.filter { $0.roomID == room.id }.map(\.id))
        let mine = keepNotesBehind ? [] : state.notes.filter { readingIDs.contains($0.readingID) && $0.authorID == me.id }
        if !keepNotesBehind {
            state.notes.removeAll { readingIDs.contains($0.readingID) && $0.authorID == me.id }
        }
        // Highlights stay, always — a mark on a shared page, not a
        // possession.
        state.memberships.removeAll { $0.roomID == room.id && $0.personID == me.id }
        state.rooms.removeAll { $0.id == room.id }  // local copy of a departed room
        state.currentRoomID = state.rooms.first?.id
        persist()
        if let remote, remote.isSignedIn {
            let roomID = room.id
            let personID = me.id
            for note in mine {
                pendingNoteDeletes[note.id] = PendingNoteDelete(readingID: note.readingID, voice: note.kind == .voice)
            }
            Task { [weak self] in
                // Taking the notes back has to happen while the membership
                // still exists: the notes' own policy is the member's.
                for note in mine {
                    if (try? await remote.deleteNote(id: note.id, readingID: note.readingID, voice: note.kind == .voice)) != nil {
                        self?.pendingNoteDeletes.removeValue(forKey: note.id)
                    }
                }
                // The nudge goes first, and it has to: once the membership
                // row is gone the channel's own policy refuses this device,
                // and the room would hear nothing at all. The others pull a
                // beat later, by which time the delete has landed — and
                // their next foreground is the backstop if it hasn't.
                await self?.presence.announceChange()
                try? await remote.deleteMembership(roomID: roomID, personID: personID)
                // The room this device is looking at has changed; the line
                // follows it.
                await self?.openRoomChannel()
            }
        } else {
            Task { [weak self] in await self?.openRoomChannel() }
        }
    }

    func pickInk(_ ink: Ink, in room: Room) {
        guard let me = state.me,
              let index = state.memberships.firstIndex(where: { $0.roomID == room.id && $0.personID == me.id })
        else { return }
        state.memberships[index].ink = ink
        persist()
        if let remote, remote.isSignedIn {
            let membership = state.memberships[index]
            let roomID = room.id
            let personID = me.id
            pushing {
                try? await remote.push(membership: membership)
                // Remembered beside the membership, so that leaving —
                // which deletes the membership — does not also delete the
                // choice (§6.10).
                await remote.rememberInk(ink, roomID: roomID, personID: personID)
            }
        }
    }

    /// Coming back to a room you were in before: put your own ink on again.
    ///
    /// §6.10 asks that a re-invited person's ink and notes reattach rather
    /// than duplicating. The notes always did — they are keyed by the
    /// author's account id. The ink could not, because it lives on the
    /// membership row and leaving deletes it; `room_inks` is the memory that
    /// outlives it, and this is where it is put back on.
    ///
    /// Never over somebody else: in a room of three or more ink *is*
    /// identity (§4.5), so a colour that has since been taken stays taken and
    /// the room asks for a new one the way it always would.
    private func restoreInk(in roomID: UUID) async {
        guard let remote, remote.isSignedIn, let me = state.me,
              let room = state.rooms.first(where: { $0.id == roomID }),
              let index = state.memberships.firstIndex(where: {
                  $0.roomID == roomID && $0.personID == me.id
              }),
              state.memberships[index].ink == nil,
              let remembered = await remote.rememberedInk(roomID: roomID, personID: me.id)
        else { return }
        let taken = Set(members(of: room).compactMap(\.ink))
        guard !taken.contains(remembered) else { return }
        pickInk(remembered, in: room)
    }

    // MARK: - Readings and the fire

    /// The room's open reading: of the books it has begun and not finished,
    /// the one last begun, or the one you last read in, whichever is later
    /// (I48). It was the first ever begun, so a second book started beside
    /// it was read once and never seen again.
    func openReading(in room: Room) -> Reading? {
        openReadings(in: room).first
    }

    /// Every book the room has begun and not finished, the latest first.
    func openReadings(in room: Room) -> [Reading] {
        func touched(_ reading: Reading) -> Date {
            let read = state.positions
                .first { $0.readingID == reading.id && $0.personID == state.me?.id }?.updatedAt
            return max(reading.startedAt, read ?? .distantPast)
        }
        return state.readings
            .filter { $0.roomID == room.id && !$0.isFinished }
            .sorted { touched($0) > touched($1) }
    }

    /// The room's reading of a book, begun if it has not been: a book the
    /// room already has open is the same reading, never a second one.
    func reading(of bookID: String, in room: Room) -> Reading {
        openReadings(in: room).first { $0.bookID == bookID } ?? startReading(bookID: bookID, in: room)
    }

    /// The shelf: every finished reading, oldest first (S10).
    func shelf(of room: Room) -> [Reading] {
        state.readings
            .filter { $0.roomID == room.id && $0.isFinished }
            .sorted { ($0.finishedAt ?? .distantPast) < ($1.finishedAt ?? .distantPast) }
    }

    /// The books you finished in rooms you are no longer in — left, or
    /// closed (§6.8: leaving keeps them). First finished first, as a shelf
    /// is (I47).
    var booksFromElsewhere: [Reading] {
        let rooms = Set(state.rooms.map(\.id))
        return YourShelf.embers(readings: state.readings.filter { !rooms.contains($0.roomID) })
    }

    @discardableResult
    func startReading(bookID: String, in room: Room) -> Reading {
        let scale = Bible.book(id: bookID)?.scale ?? .medium
        // Seeded with the starter's version for the builds that still set
        // a reading's page from it (A42); this one reads your own (A60).
        let reading = Reading(
            roomID: room.id, bookID: bookID, startedAt: Date(),
            handiwork: Handiwork(scale: scale), translation: state.me?.translation ?? room.translation)
        state.readings.append(reading)
        persist()
        pushReadingRemote(reading)
        return reading
    }

    private func pushReadingRemote(_ reading: Reading) {
        guard let remote, remote.isSignedIn else { return }
        pushing { try? await remote.push(reading: reading) }
    }

    func quietDays(for room: Room) -> [QuietDay] {
        state.quietDays.filter { $0.roomID == room.id }
    }

    func fireState(of reading: Reading, at now: Date = Date()) -> FireState {
        guard let room = state.rooms.first(where: { $0.id == reading.roomID }) else { return .catching }
        return reading.handiwork.state(at: now, bankedIntervals: quietDays(for: room).bankedIntervals)
    }

    /// Fuel is reading (§4.1). Called as Scripture scrolls under the
    /// reader; the engine's own throttle makes frequency harmless.
    func recordReadingActivity(reading: Reading, at address: VerseAddress) {
        guard let me = state.me,
              let index = state.readings.firstIndex(where: { $0.id == reading.id }),
              let room = state.rooms.first(where: { $0.id == reading.roomID })
        else { return }
        let banked = quietDays(for: room).bankedIntervals
        state.readings[index].handiwork.feed(by: me.id, at: Date(), bankedIntervals: banked)
        savePosition(reading: reading, address: address)
        persist()
        // The other phone learns of this feeding through the rolling
        // window — steady needs to know two people fed the same fire. One
        // push per credited event, and the fire row rides along.
        if let remote, remote.isSignedIn,
           let event = state.readings[index].handiwork.recentFuel.last,
           event.personID == me.id, event.at != lastPushedFuelAt {
            lastPushedFuelAt = event.at
            let updated = state.readings[index]
            pushing {
                // The reading row first: a fuel event landing before its
                // reading exists fails the foreign key and is lost.
                try? await remote.push(reading: updated)
                try? await remote.push(fuel: event, readingID: updated.id)
            }
        }
    }

    private var lastPushedFuelAt = Date.distantPast

    func savePosition(reading: Reading, address: VerseAddress) {
        guard let me = state.me else { return }
        let position = ReadingPosition(
            readingID: reading.id, personID: me.id,
            chapter: address.chapter, verse: address.verse, updatedAt: Date())
        if let index = state.positions.firstIndex(where: { $0.readingID == reading.id && $0.personID == me.id }) {
            state.positions[index] = position
        } else {
            state.positions.append(position)
        }
        persist()
        if let remote, remote.isSignedIn {
            Task { try? await remote.push(position: position) }
        }
    }

    /// Where I am in a reading — mine, not the room's (§03).
    func myPosition(in reading: Reading) -> VerseAddress {
        guard let me = state.me,
              let position = state.positions.first(where: { $0.readingID == reading.id && $0.personID == me.id })
        else { return VerseAddress(bookID: reading.bookID, chapter: 1, verse: 1) }
        return VerseAddress(bookID: reading.bookID, chapter: position.chapter, verse: position.verse)
    }

    // MARK: The ribbon (ledger A30)

    func ribbon(in reading: Reading) -> Ribbon? {
        state.ribbons.first { $0.readingID == reading.id }
    }

    /// Closing the book leaves the ribbon where you were. One per reading,
    /// last placed wins; placing it where it already is says nothing.
    /// One you laid by hand stays where you laid it (A77).
    func leaveTheRibbon(in reading: Reading, at address: VerseAddress, byHand: Bool = false) {
        guard let me = state.me, !reading.isFinished else { return }
        if !byHand, laidRibbon(in: reading) != nil { return }
        let placed = Ribbon(readingID: reading.id, personID: me.id, chapter: address.chapter, verse: address.verse, placedAt: Date())
        if let existing = ribbon(in: reading),
           existing.chapter == placed.chapter, existing.verse == placed.verse, existing.personID == placed.personID {
            return
        }
        state.ribbons.removeAll { $0.readingID == reading.id }
        state.ribbons.append(placed)
        persist()
        if let remote, remote.isSignedIn {
            sayItAgainIfNeeded(reading.id, .ribbon(readingID: reading.id))
        }
    }

    /// The ribbon, if it is somewhere other than where you are. Offered,
    /// never applied; and never in the same sentence as your own place.
    func ribbonWorthOffering(in reading: Reading) -> Ribbon? {
        guard !reading.isFinished else { return nil }
        // Yours, laid by hand, comes before wherever anybody has carried it.
        let laid = laidRibbon(in: reading).flatMap { at in
            state.me.map { Ribbon(readingID: reading.id, personID: $0.id, chapter: at.chapter, verse: at.verse, placedAt: .now) }
        }
        guard let ribbon = laid ?? ribbon(in: reading) else { return nil }
        let mine = myPosition(in: reading)
        if ribbon.chapter == mine.chapter && ribbon.verse == mine.verse { return nil }
        return ribbon
    }

    /// The room's last activity line ("Ruth read this morning") — from the
    /// one last-read stamp the rolling record keeps (§13). The line is a
    /// person, so tapping it goes to them (S12).
    func lastReader(in room: Room) -> (personID: UUID, line: String)? {
        guard let reading = openReading(in: room) ?? shelf(of: room).last,
              let lastFuel = reading.handiwork.lastFuelAt
        else { return nil }
        guard let feeder = reading.handiwork.recentFuel.last.map(\.personID),
              let person = person(feeder), person.id != state.me?.id
        else { return nil }
        return (person.id, Copy.readRecently(firstName(person.name), RibbonClock.phrase(for: lastFuel)))
    }

    /// Marking a quiet day (§4.7) banks the fire for the room. The room
    /// sees who did it — an act of care, performed in public.
    func markQuietDay(in room: Room) {
        guard let me = state.me else { return }
        let day = QuietDay(roomID: room.id, personID: me.id, markedAt: Date(), timeZone: .current)
        guard !state.quietDays.contains(where: {
            $0.roomID == room.id && $0.personID == me.id && $0.localDate == day.localDate
        }) else { return }
        state.quietDays.append(day)
        persist()
        sayItAgainIfNeeded(day.id, .quietDay(day.id))
    }

    /// Takes a finished book off the room's shelf (I47) — for the whole
    /// room, after a question that says so. Its ember goes from the jar,
    /// and with it everything that was left in the book: notes, marks,
    /// places, the ribbon, the cards. Gone here at once; the backend is
    /// asked now and on every pull after until it has let it go, and the
    /// other phones drop it when they next pull.
    func takeOffTheShelf(_ reading: Reading) {
        guard reading.isFinished else { return }
        let id = reading.id
        forget(readings: [id])
        persist()
        guard let remote, remote.isSignedIn else { return }
        pendingReadingDeletes.insert(id)
        Task { try? await remote.deleteReading(id: id) }
    }

    /// Everything this phone holds for some readings, gone.
    private func forget(readings ids: Set<UUID>) {
        state.exchanges.removeAll { $0.readingID.map(ids.contains) == true }
        for id in ids { state.laidRibbons[id] = nil }
        state.readings.removeAll { ids.contains($0.id) }
        state.notes.removeAll { ids.contains($0.readingID) }
        state.highlights.removeAll { ids.contains($0.readingID) }
        state.positions.removeAll { ids.contains($0.readingID) }
        state.ribbons.removeAll { ids.contains($0.readingID) }
        state.cards.removeAll { ids.contains($0.readingID) }
    }

    /// Whether you have marked today quiet in this room already (I47).
    func markedQuietDayToday(in room: Room) -> Bool {
        guard let me = state.me else { return false }
        let today = QuietDay(roomID: room.id, personID: me.id, markedAt: Date(), timeZone: .current).localDate
        return state.quietDays.contains { $0.roomID == room.id && $0.personID == me.id && $0.localDate == today }
    }

    func activeQuietDay(in room: Room, at now: Date = Date()) -> QuietDay? {
        quietDays(for: room).first { $0.bankedInterval?.contains(now) == true }
    }

    /// Finishing a book (§6.5): the handiwork becomes an ember. Once: a
    /// book somebody else in the room has already put on the shelf keeps
    /// the day they did it, however late this phone puts it there (I46).
    func finishReading(_ reading: Reading) {
        guard let index = state.readings.firstIndex(where: { $0.id == reading.id }),
              state.readings[index].finishedAt == nil
        else { return }
        state.readings[index].finishedAt = Date()
        persist()
        pushReadingRemote(state.readings[index])
    }

    // MARK: - Notes

    func notes(in reading: Reading) -> [Note] {
        state.notes
            .filter { $0.readingID == reading.id }
            .sorted { $0.verse < $1.verse }
    }

    func notes(in reading: Reading, chapter: Int) -> [Note] {
        notes(in: reading).filter { $0.verse.chapter == chapter }
    }

    /// Whether anybody has left a note in any book this room has read
    /// (I47): the shelf waits for it.
    func somethingSaid(in room: Room) -> Bool {
        let readings = Set(state.readings.filter { $0.roomID == room.id }.map(\.id))
        return state.notes.contains { readings.contains($0.readingID) }
    }

    /// What someone said, found (S23): every note the room has left, in
    /// every reading it has done — the open one included, because the shelf
    /// is the room's whole memory and not only its finished books. Written
    /// notes by their words, voice notes by their transcripts; any case, any
    /// accent.
    ///
    /// A note left for you and not yet found is not searched. Its words are
    /// the verse's to give you (§6.3), and the room already lists it waiting.
    ///
    /// The open book first, then the shelf from the latest ember back; inside
    /// a book, verse order. A search begins at two characters, as the
    /// chooser's does (S13). Everything here is on the phone, so it works
    /// offline and says nothing about what is not (S23).
    func notes(in room: Room, matching query: String) -> [Note] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2, let me = state.me else { return [] }
        let readings = openReadings(in: room) + shelf(of: room).reversed()
        return readings.flatMap { reading in
            notes(in: reading).filter { note in
                guard note.authorID == me.id || note.foundBy.contains(me.id) else { return false }
                return (note.body ?? note.transcript)?.localizedStandardContains(query) == true
            }
        }
    }

    /// Notes left for me that I haven't found yet — the room's waiting rows
    /// (S01). Rows, never a count, never a badge.
    func waitingNotes(in room: Room) -> [Note] {
        guard let me = state.me else { return [] }
        // In every book the room has open, the one you are in first.
        return openReadings(in: room).flatMap { reading in
            notes(in: reading).filter { $0.authorID != me.id && !$0.foundBy.contains(me.id) }
        }
    }

    @discardableResult
    func leaveWrittenNote(_ body: String, at verse: VerseAddress, in reading: Reading) -> Note {
        guard let me = state.me else { fatalError("note before person") }
        let note = Note(
            readingID: reading.id, authorID: me.id, verse: verse,
            kind: .written, body: body, createdAt: Date(), isPending: true)
        state.notes.append(note)
        recordReadingActivity(reading: reading, at: verse)
        persist()
        if let remote, remote.isSignedIn {
            let noteToPush = note
            pushing { [weak self] in
                if (try? await remote.push(note: noteToPush, fileURL: nil)) != nil {
                    self?.markNoteSent(noteToPush.id)
                }
            }
        }
        return note
    }

    @discardableResult
    func leaveVoiceNote(audioURL: URL, waveform: [Float], at verse: VerseAddress, in reading: Reading) -> Note {
        guard let me = state.me else { fatalError("note before person") }
        let note = Note(
            readingID: reading.id, authorID: me.id, verse: verse,
            kind: .voice, audioPath: audioURL.lastPathComponent,
            waveform: waveform, transcriptState: .pending, createdAt: Date(), isPending: true)
        state.notes.append(note)
        recordReadingActivity(reading: reading, at: verse)
        persist()
        let noteID = note.id
        Task {
            let transcript = await Transcriber.transcribe(url: audioURL)
            self.setTranscript(noteID: noteID, transcript: transcript)
        }
        if let remote, remote.isSignedIn {
            let noteToPush = note
            pushing { [weak self] in
                if (try? await remote.push(note: noteToPush, fileURL: audioURL)) != nil {
                    self?.markNoteSent(noteToPush.id)
                }
            }
        }
        return note
    }

    func markNoteSent(_ noteID: UUID) {
        liveRows.landed(noteID)
        guard let index = state.notes.firstIndex(where: { $0.id == noteID }) else { return }
        state.notes[index].isPending = false
        persist()
    }

    func retryTranscript(_ note: Note) {
        guard let path = note.audioPath else { return }
        setTranscriptState(noteID: note.id, state: .pending)
        Task {
            let url = await store.audioFileURL(path)
            let transcript = await Transcriber.transcribe(url: url)
            self.setTranscript(noteID: note.id, transcript: transcript)
        }
    }

    private func setTranscript(noteID: UUID, transcript: String?) {
        guard let index = state.notes.firstIndex(where: { $0.id == noteID }) else { return }
        state.notes[index].transcript = transcript
        state.notes[index].transcriptState = transcript == nil ? .failed : .ready
        persist()
    }

    private func setTranscriptState(noteID: UUID, state newState: TranscriptState) {
        guard let index = state.notes.firstIndex(where: { $0.id == noteID }) else { return }
        state.notes[index].transcriptState = newState
    }

    /// The mark settles to found. The author is never told (§6.3 — no read
    /// receipts).
    func markFound(_ note: Note) {
        guard let me = state.me, note.authorID != me.id,
              let index = state.notes.firstIndex(where: { $0.id == note.id })
        else { return }
        state.notes[index].foundBy.insert(me.id)
        persist()
        if let remote, remote.isSignedIn {
            let noteID = note.id
            let personID = me.id
            Task { try? await remote.push(noteFoundID: noteID, personID: personID) }
        }
    }

    /// Take back your own note: the mark and the note vanish with no
    /// tombstone (S04).
    func takeBack(_ note: Note) {
        guard note.authorID == state.me?.id else { return }
        if let path = note.audioPath {
            Task { try? FileManager.default.removeItem(at: await store.audioFileURL(path)) }
        }
        state.notes.removeAll { $0.id == note.id }
        persist()
        if let remote, remote.isSignedIn {
            let voice = note.kind == .voice
            pendingNoteDeletes[note.id] = PendingNoteDelete(readingID: note.readingID, voice: voice)
            pushing { [weak self] in
                if (try? await remote.deleteNote(id: note.id, readingID: note.readingID, voice: voice)) != nil {
                    self?.liveRows.gone(note.id)
                    self?.pendingNoteDeletes.removeValue(forKey: note.id)
                }
            }
        }
    }

    func editWrittenNote(_ note: Note, body: String) {
        guard note.authorID == state.me?.id,
              let index = state.notes.firstIndex(where: { $0.id == note.id })
        else { return }
        state.notes[index].body = body
        state.notes[index].isPending = true
        persist()
        if let remote, remote.isSignedIn {
            let updated = state.notes[index]
            pendingNotePushes.insert(updated.id)
            pushing { [weak self] in
                if (try? await remote.push(note: updated, fileURL: nil)) != nil {
                    self?.pendingNotePushes.remove(updated.id)
                    self?.markNoteSent(updated.id)
                }
            }
        }
    }

    // MARK: - Highlights

    func highlights(in reading: Reading, chapter: Int) -> [Highlight] {
        state.highlights.filter { $0.readingID == reading.id && $0.range.chapter == chapter }
    }

    func highlights(in reading: Reading) -> [Highlight] {
        state.highlights
            .filter { $0.readingID == reading.id }
            .sorted { $0.range.start < $1.range.start }
    }

    /// The last ink I used — pre-selected so the common case is one tap
    /// (S06).
    private(set) var lastUsedInk: Ink = .ochre

    @discardableResult
    func addHighlight(_ range: VerseRange, ink: Ink, in reading: Reading) -> Highlight? {
        guard let me = state.me else { return nil }
        let highlight = Highlight(readingID: reading.id, authorID: me.id, range: range, ink: ink, createdAt: Date())
        state.highlights.append(highlight)
        lastUsedInk = ink
        recordReadingActivity(reading: reading, at: range.start)
        persist()
        sayItAgainIfNeeded(highlight.id, .highlight(highlight.id))
        return highlight
    }

    /// You cannot remove someone else's mark (S06).
    func removeHighlight(_ highlight: Highlight) {
        guard highlight.authorID == state.me?.id else { return }
        state.highlights.removeAll { $0.id == highlight.id }
        persist()
        if let remote, remote.isSignedIn {
            let id = highlight.id
            pendingHighlightDeletes.insert(id)
            pushing { [weak self] in
                if (try? await remote.deleteHighlight(id: id)) != nil {
                    self?.liveRows.gone(id)
                    self?.pendingHighlightDeletes.remove(id)
                }
            }
        }
    }

    /// My ink for a highlight right now: my membership ink when the room is
    /// three or more, else free choice.
    func inkForNewHighlight(in room: Room) -> Ink? {
        // Any ink, in a room of any size (A77): *"users also like being able
        // to highlight in any color"*. Who made a mark is a tap away.
        nil
    }

    // MARK: - Reflection Cards (§4.6, S08, S09)

    /// Ribbon's card for a chapter, made the first time anyone here reaches
    /// its end. Its id is the same on every phone (A75), so two people
    /// arriving at once make one card.
    func card(for reading: Reading, chapter: Int) -> ReflectionCard {
        if let existing = state.cards.first(where: {
            $0.readingID == reading.id && $0.chapter == chapter && !$0.byTheRoom
        }) {
            return existing
        }
        let prompt = ReflectionPrompts.prompt(for: chapter)
        let newCard = ReflectionCard(
            id: ChapterCards.ribbonCardID(readingID: reading.id, chapter: chapter),
            readingID: reading.id, chapter: chapter, question: prompt, state: .sealed)
        state.cards.append(newCard)
        persist()
        if let remote, remote.isSignedIn {
            pushing { try? await remote.push(card: newCard) }
        }
        return newCard
    }

    /// Every card standing at a chapter's end: Ribbon's, and the room's own
    /// question if someone has asked one.
    func cards(for reading: Reading, chapter: Int) -> [ReflectionCard] {
        _ = card(for: reading, chapter: chapter)
        return ChapterCards.standing(state.cards, readingID: reading.id, chapter: chapter)
    }

    /// Whether the project knows cards the room writes, asked on each
    /// refresh until the answer is yes.
    private(set) var serverCardsByTheRoom = false

    /// Whether you may ask the room a question at this chapter: signed in,
    /// on a project that has it, while no question of the room's stands
    /// here (§6.1: absent rather than dead).
    func roomMayAsk(_ reading: Reading, chapter: Int) -> Bool {
        remote != nil && isSignedIn && serverCardsByTheRoom
            && ChapterCards.roomMayAsk(state.cards, readingID: reading.id, chapter: chapter)
    }

    enum Asking { case asked, someoneAskedFirst }

    /// The room's own question for a chapter, asked (A75). It goes to the
    /// server first and is kept here only once it is there: there is one of
    /// the room's at a time, and the server is what says whose it is.
    func askTheRoom(_ question: String, reading: Reading, chapter: Int) async throws -> Asking {
        guard let remote, let me = state.me, let cleaned = RoomQuestion.cleaned(question) else {
            return .someoneAskedFirst
        }
        let card = ReflectionCard(
            readingID: reading.id, chapter: chapter, question: cleaned, state: .sealed,
            byTheRoom: true, writtenBy: me.id)
        guard try await remote.ask(card: card) else {
            await refreshFromRemote()
            return .someoneAskedFirst
        }
        state.cards.append(card)
        persist()
        return .asked
    }

    func answerCard(_ card: ReflectionCard, answer: String, in room: Room) {
        guard let me = state.me,
              let index = state.cards.firstIndex(where: { $0.id == card.id })
        else { return }
        state.cards[index].answers[me.id] = answer

        let roomMembers = members(of: room)
        let allAnswered = !roomMembers.isEmpty && roomMembers.allSatisfy { member in
            state.cards[index].answers[member.personID] != nil
        }
        if allAnswered {
            state.cards[index].state = .open
            if state.cards[index].openedAt == nil {
                state.cards[index].openedAt = Date()
            }
        }
        let updated = state.cards[index]
        persist()
        sayItAgainIfNeeded(updated.id, .cardAnswer(cardID: updated.id))
    }

    func setDownCard(_ card: ReflectionCard) {
        guard let index = state.cards.firstIndex(where: { $0.id == card.id }) else { return }
        state.cards[index].state = .setDown
        let updated = state.cards[index]
        persist()
        if let remote, remote.isSignedIn {
            pushing { try? await remote.push(card: updated) }
        }
    }

    // MARK: - What passes between people (A77)

    /// Whether the project has somewhere to keep it, asked on each refresh
    /// until the answer is yes.
    private(set) var serverExchanges = false

    /// Whether anything said here would reach anybody. On a phone with no
    /// account it is all your own, and kept here.
    func mayExchange(in room: Room) -> Bool {
#if DEBUG
        if pretending { return true }
#endif
        guard !room.isPaused else { return false }
        guard remote != nil, isSignedIn else { return members(of: room).count <= 1 }
        return serverExchanges
    }

    func exchanges(in room: Room) -> [Exchange] {
        state.exchanges.filter { $0.roomID == room.id }
    }

    /// Say one thing. It is here at once, and on its way.
    @discardableResult
    func say(
        _ kind: ExchangeKind, in room: Room, reading: Reading? = nil, about: UUID? = nil,
        to person: UUID? = nil, verse: VerseAddress? = nil, body: String? = nil,
        word: GivenWord? = nil, at: Date? = nil
    ) -> Exchange? {
        guard let me = state.me else { return nil }
        let said = body.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .flatMap { $0.isEmpty ? nil : String($0.prefix(Exchanges.longest)) }
        if kind == .reply || kind == .prayer, said == nil { return nil }
        let exchange = Exchange(
            roomID: room.id, readingID: reading?.id, kind: kind, about: about, personID: me.id,
            toID: person, verse: verse, body: said, word: word, at: at, createdAt: Date())
        state.exchanges.append(exchange)
        persist()
        sayItAgainIfNeeded(exchange.id, .exchange(exchange.id))
        return exchange
    }

    /// Take back something you said. Only yours.
    func takeBack(_ exchange: Exchange) {
        guard exchange.personID == state.me?.id else { return }
        let id = exchange.id
        state.exchanges.removeAll { $0.id == id || $0.about == id }
        state.unsaid.removeValue(forKey: id)
        if let remote, remote.isSignedIn {
            state.pendingExchangeDeletes.insert(id)
            persist()
            pushing { [weak self] in
                if (try? await remote.deleteExchange(id: id)) != nil {
                    self?.state.pendingExchangeDeletes.remove(id)
                    self?.persist()
                }
            }
        } else {
            persist()
        }
    }

    /// Say it, or take it back: a second tap undoes the first.
    func toggle(_ kind: ExchangeKind, about id: UUID, in room: Room, reading: Reading?) {
        guard let me = state.me else { return }
        if let mine = Exchanges.mine(kind, about: id, by: me.id, in: exchanges(in: room)) {
            takeBack(mine)
        } else {
            say(kind, in: room, reading: reading, about: id)
        }
    }

    /// To be talked about, or not after all: yours is taken back; one
    /// somebody else asked for is said to have been talked about.
    func toggleTalkLater(about id: UUID, in room: Room, reading: Reading?) {
        guard let me = state.me else { return }
        let all = exchanges(in: room)
        guard Exchanges.isToTalkAbout(id, in: all) else {
            say(.talkLater, in: room, reading: reading, about: id)
            return
        }
        let others = all.contains { $0.kind == .talkLater && $0.about == id && $0.personID != me.id }
        if !others, let mine = all.last(where: { $0.kind == .talkLater && $0.about == id }) {
            takeBack(mine)
        } else {
            say(.talked, in: room, reading: reading, about: id)
        }
    }

    // MARK: Tonight

    func evening(in room: Room, now: Date = Date()) -> Evening {
        guard let me = state.me else { return .open }
        return Exchanges.evening(in: exchanges(in: room), for: me.id, now: now)
    }

    /// The people an evening is agreed with, besides you.
    func company(_ evening: Evening) -> [UUID] {
        guard case .agreed(let ask, let yes) = evening else { return [] }
        return ([ask.personID] + yes).filter { $0 != state.me?.id }
    }

    func askTonight(at hour: Date, in room: Room) {
        say(.tonight, in: room, at: hour)
        remindOfTheEvening(in: room)
    }

    func answer(_ ask: Exchange, _ yes: Bool, in room: Room) {
        say(yes ? .yes : .notTonight, in: room, about: ask.id)
        remindOfTheEvening(in: room)
    }

    /// The phone's own reminder at the hour, while the evening is agreed;
    /// gone when it is not.
    func remindOfTheEvening(in room: Room) {
        let id = "\(room.id.uuidString).evening"
        let evening = self.evening(in: room)
        guard case .agreed(let ask, _) = evening, let hour = ask.at, hour > Date(),
              notificationPrefs(for: room).readTonight
        else {
            Notifications.forget(ids: [id])
            return
        }
        let names = company(evening).compactMap { person($0).map { firstName($0.name) } }
        Notifications.remind(id: id, line: Copy.eveningReminder(names), at: hour, to: .room(roomID: room.id))
    }

    // MARK: Catch up

    /// Everything left for you since you last caught up.
    func leftForMe(in room: Room) -> [LeftForYou] {
        guard let me = state.me else { return [] }
        let ids = Set(state.readings.filter { $0.roomID == room.id && !$0.isFinished }.map(\.id))
        let since = state.caughtUp[room.id] ?? myMembership(in: room)?.joinedAt ?? .distantPast
        return CatchUp.left(
            for: me.id,
            notes: state.notes.filter { ids.contains($0.readingID) },
            marks: state.highlights.filter { ids.contains($0.readingID) },
            exchanges: exchanges(in: room), since: since)
    }

    /// You have been through it, up to here.
    func caughtUp(in room: Room, through date: Date) {
        if let already = state.caughtUp[room.id], already >= date { return }
        state.caughtUp[room.id] = date
        persist()
    }

    /// Rooms this phone was already in when catching up arrived start from
    /// today: a year of marks is not news.
    private func startCatchingUp() {
        let new = state.rooms.filter { state.caughtUp[$0.id] == nil }
        guard !new.isEmpty else { return }
        for room in new { state.caughtUp[room.id] = Date() }
        persist()
    }

    private func mergeExchanges(_ graph: RoomGraph) {
        startCatchingUp()
        guard graph.exchangesComplete else { return }
        let deleting = state.pendingExchangeDeletes
        var stillGoingUp: Set<UUID> = []
        for write in state.unsaid.values {
            if case .exchange(let id) = write { stillGoingUp.insert(id) }
        }
        let pulled = graph.exchanges.compactMap(\.exchange).filter { !deleting.contains($0.id) }
        let here = Set(pulled.map(\.id))
        let rooms = Set(graph.rooms.map(\.id))
        // The backend's answer is the whole of it, bar what is still on its
        // way up from here and what is in rooms it did not answer for.
        let kept = state.exchanges.filter { one in
            !here.contains(one.id) && (!rooms.contains(one.roomID) || stillGoingUp.contains(one.id))
        }
        let next = (kept + pulled).sorted { $0.createdAt < $1.createdAt }
        if next != state.exchanges { state.exchanges = next }
        for room in state.rooms { remindOfTheEvening(in: room) }
    }

    // MARK: The ribbon, laid by hand

    /// Lay the ribbon at a verse yourself. Closing the book leaves it there.
    func layTheRibbon(in reading: Reading, at address: VerseAddress) {
        state.laidRibbons[reading.id] = address
        leaveTheRibbon(in: reading, at: address, byHand: true)
    }

    /// Where you laid it. It stays there on this phone whoever closes the
    /// book after you.
    func laidRibbon(in reading: Reading) -> VerseAddress? { state.laidRibbons[reading.id] }

    /// Let it be carried along with you again.
    func liftTheRibbon(in reading: Reading) {
        state.laidRibbons[reading.id] = nil
        persist()
    }

    // MARK: - Settings

    var settings: AppSettings { state.settings }

    func updateSettings(_ transform: (inout AppSettings) -> Void) {
        let before = state.settings
        transform(&state.settings)
        persist()
        if state.settings.quietHoursStart != before.quietHoursStart
            || state.settings.quietHoursEnd != before.quietHoursEnd {
            pushSettingsChanged()
        }
    }

    func notificationPrefs(for room: Room) -> RoomNotificationPrefs {
        state.settings.roomNotifications[room.id] ?? RoomNotificationPrefs()
    }

    func setNotificationPrefs(_ prefs: RoomNotificationPrefs, for room: Room) {
        state.settings.roomNotifications[room.id] = prefs
        persist()
        pushSettingsChanged()
    }

    /// What the translation picker offers: the bundled two always, plus
    /// the licensed editions (NKJV, NIV, NASB 1995 — §16.8, decided).
    /// Streaming needs no account: the proxy is public-read behind the
    /// publishable key, so licensed translations don't wait for sync.
    var availableTranslations: [Translation] {
        TranslationRegistry.bundled + TranslationRegistry.licensed.filter(\.isConfigured)
    }

    /// Your version, on your page alone (A60). Nobody else's page changes:
    /// a mark you make lands on the same original words in theirs. The
    /// room's and the reading's versions are left alone; only older builds
    /// still read them.
    func setTranslation(_ translation: TranslationID) {
        state.me?.translation = translation
        persist()
        pushProfileRemote()
    }

    func updateMe(name: String) {
        state.me?.name = name
        persist()
        pushProfileRemote()
    }

    private func pushProfileRemote(portraitData: Data? = nil) {
        guard let remote, remote.isSignedIn, let me = state.me else { return }
        pushing { try? await remote.push(profile: me, portraitData: portraitData) }
    }

    func markMarginHintSeen() {
        state.hasSeenMarginHint = true
        persist()
    }

    func markFirePulled() {
        guard !state.hasPulledTheFire else { return }
        state.hasPulledTheFire = true
        persist()
    }

    /// The one ask about notifications (§6.1, S19): not on first launch,
    /// never with the system prompt first — the first time there is
    /// somebody whose note there could be, and only once.
    func shouldAskAboutNotifications(in room: Room) -> Bool {
        !state.hasAskedAboutNotifications && !Notifications.allowed && members(of: room).count > 1
    }

    /// Whose name the ask says: whoever last left a note here, else the
    /// first other person in the room.
    func whoTheAskIsAbout(in room: Room) -> String? {
        let me = state.me?.id
        let others = members(of: room).map(\.personID).filter { $0 != me }
        guard let first = others.first else { return nil }
        let readingIDs = Set(state.readings.filter { $0.roomID == room.id }.map(\.id))
        let mostRecent = state.notes
            .filter { readingIDs.contains($0.readingID) && others.contains($0.authorID) }
            .max { $0.createdAt < $1.createdAt }?.authorID
        return person(mostRecent ?? first)?.name
    }

    func markAskedAboutNotifications() {
        guard !state.hasAskedAboutNotifications else { return }
        state.hasAskedAboutNotifications = true
        persist()
    }

    // MARK: - What's new (A61, I38)
    //
    // One screen, once per release, after the launch mark and before the
    // room — the owner's call, reversing §6.2's "no what's new" knowingly.
    // Who sees it is decided in the core (`WhatsNew`); this is the phone's
    // half: what it knew before this launch, what it remembers afterwards,
    // and the one decision a launch makes.

    /// Whether a person was on this phone before this launch — `hasHistory`
    /// in `WhatsNew`'s terms. Taken from the state the model was built
    /// with, which is what came off disk, and never from `state` later: the
    /// way in makes a person a minute into a fresh install, and a fresh
    /// install asked a minute later would read as an update and be shown a
    /// tour of an app it has only just met (§6.1).
    private let hadAPersonBeforeThisLaunch: Bool

    /// Something tapped outside the app has sent it somewhere this launch:
    /// an invite link, a widget's or a Live Activity's room, a notification,
    /// the home-screen fire. Every one of them comes through
    /// `handleInviteURL`, the notification router's `deliver`, or the
    /// fire's activity in `RibbonApp`, which is why it is said there and
    /// nowhere else.
    @ObservationIgnored private var sentSomewhere = false

    /// Whether the launch the decision was made for was a plain one. Nil
    /// until `decideWhatsNew` has run, which it does once per model — once
    /// per cold start, the only kind of launch that can follow an update.
    @ObservationIgnored private var whatsNewPlainLaunch: Bool?

    /// The release the screen is showing, or nil when there is no screen.
    /// The root draws the cover while this is set, with the room already
    /// built underneath it, so leaving is one movement from reading.
    private(set) var whatsNew: WhatsNewRelease?

    /// Somebody who already uses Ribbon is being shown round the new look
    /// (I48).
    private(set) var showingRound = false

    /// They have been, or would rather not be.
    func shownRound() {
        showingRound = false
        guard !state.hasSeenNewLook else { return }
        state.hasSeenNewLook = true
        persist()
    }

    /// A tap from outside has arrived. Before the decision it makes this
    /// launch not a plain one, so the screen waits for the next; with the
    /// screen up, it takes the screen with it — the tap goes where it
    /// meant rather than arriving underneath a page of news.
    func sentFromOutside() {
        sentSomewhere = true
        // Owed still: the next plain launch shows them round.
        showingRound = false
        leaveWhatsNew()
    }

    /// The launch's one decision (§12.2), made when the launch mark has run
    /// its course and the state is loaded — whichever comes second. Every
    /// tap that brought the app here has arrived by then: a cold-start
    /// link or fire tap is buffered until the model exists, and a tapped
    /// notification waits in the router until `deliver` is set during
    /// `load()`.
    func decideWhatsNew() {
        guard whatsNewPlainLaunch == nil else { return }
        let plainLaunch = !sentSomewhere
        whatsNewPlainLaunch = plainLaunch
        let lastSeen = state.whatsNewSeen
        let hasHistory = hadAPersonBeforeThisLaunch
        // Only for someone who has already been through the way in. With no
        // person here the core can still answer yes — a phone that saw an
        // older release and then lost its person — but the four questions
        // are what this phone is about to show, and a tour in front of them
        // is the thing §6.1 forbids outright.
        // Somebody who knew Ribbon before the new look is shown round it
        // once (I48), in place of the release's page; it says the same and
        // more. Somebody new never needs to be.
        if !hasHistory, !state.hasSeenNewLook {
            state.hasSeenNewLook = true
            persist()
        }
        if hasHistory, isOnboardedPerson, plainLaunch, !state.hasSeenNewLook {
            showingRound = true
            recordWhatsNew(WhatsNew.releases.first?.id)
            return
        }
        let release = hasHistory && isOnboardedPerson
            ? WhatsNew.toShow(lastSeen: lastSeen, hasHistory: hasHistory, plainLaunch: plainLaunch)
            : nil
        whatsNew = release
        if release == nil {
            // A fresh install is recorded here, so the first plain launch
            // after the four questions does not describe what they have just
            // met. A launch from a tap records nothing, and is still owed.
            recordWhatsNew(WhatsNew.seenAfter(
                lastSeen: lastSeen, hasHistory: hasHistory, plainLaunch: plainLaunch, shown: false))
        }
    }

    /// The screen is in front of the person. Recorded now as well as on the
    /// way out, so that a phone put away with the screen up — and the app
    /// reclaimed in the pocket — does not show it a second time. Once per
    /// release means once.
    func whatsNewShown() {
        guard whatsNew != nil else { return }
        recordWhatsNewShown()
    }

    /// Every way out of the screen comes through here: the control at its
    /// foot, the pull down, the escape gesture, a hardware Esc, and a tap
    /// from outside the app while it is up.
    func leaveWhatsNew() {
        guard whatsNew != nil else { return }
        recordWhatsNewShown()
        whatsNew = nil
    }

    private func recordWhatsNewShown() {
        guard let plainLaunch = whatsNewPlainLaunch else { return }
        recordWhatsNew(WhatsNew.seenAfter(
            lastSeen: state.whatsNewSeen, hasHistory: hadAPersonBeforeThisLaunch,
            plainLaunch: plainLaunch, shown: true))
    }

    /// Remembered on this phone only, beside the other things it has been
    /// told or asked once; nothing about it is ever pushed.
    private func recordWhatsNew(_ id: String?) {
        guard let id, id != state.whatsNewSeen else { return }
        state.whatsNewSeen = id
        persist()
    }

    /// "Tell me": the system's own prompt, now and only now.
    /// Asked in passing, when something was just done that a notification is
    /// for (A77). Once, as ever.
    func askForNotificationsOnce() async {
        guard !state.hasAskedAboutNotifications, !Notifications.allowed else { return }
        await askForNotifications()
        for room in state.rooms { remindOfTheEvening(in: room) }
    }

    func askForNotifications() async {
        markAskedAboutNotifications()
        await Notifications.ask()
        await registerForPush()
    }

    /// Account deletion (§6.8). The notes question is asked once, at
    /// deletion, and the answer travels with the remote delete when sync
    /// exists; locally both paths clear this device.
    func deleteAccount(keepNotesBehind: Bool) {
        // The notes go first if they are being taken back, then the person
        // is forgotten — the portrait deleted and the profile emptied to a
        // neutral name (A40). The profile row itself stays, because
        // deleting it would cascade through every note they chose to leave
        // behind. Highlights stay either way: a mark on a shared page is
        // not a possession (§6.8).
        let mine = (keepNotesBehind || state.me == nil) ? [] : state.notes.filter { $0.authorID == state.me?.id }
        // Every recording on this phone goes with the state that named it —
        // theirs as well as yours, whatever was chosen about the rows.
        let recordings = state.notes.compactMap(\.audioPath)
        if !recordings.isEmpty {
            Task { [store] in
                for path in recordings {
                    try? FileManager.default.removeItem(at: await store.audioFileURL(path))
                }
            }
        }
        if let remote, remote.isSignedIn {
            Task {
                for note in mine {
                    try? await remote.deleteNote(id: note.id, readingID: note.readingID, voice: note.kind == .voice)
                }
                await remote.forgetProfile(neutralName: Copy.someone)
                if let token = Push.deviceToken { await remote.forgetPushDevice(token: token) }
                Push.forgotten()
                await remote.signOut()
            }
        }
        // What's new is about the build on this phone, not the person
        // (A61): someone who starts again here, and relaunches, has not
        // updated, and is not owed a tour of the app they have just met. A
        // phone wiped back to the four questions is a fresh install, and a
        // fresh install records the latest release — as Android does.
        let whatsNewSeen = WhatsNew.releases.first?.id ?? state.whatsNewSeen
        state = AppState()
        state.whatsNewSeen = whatsNewSeen
        // The new look is all they will ever have met here (I48).
        state.hasSeenNewLook = true
        portraits = [:]
        persist()
        RoomWatch.stop()
    }

    // MARK: - Who a link lets in (A79)

    /// Whether the project has doors, asked on each refresh until it does.
    private(set) var serverDoors = false
    /// The people let in from this phone, whose arrival is no news to it.
    @ObservationIgnored private var letInHere: Set<UUID> = []

    /// How a room's link lets people in, said while it is still only yours.
    /// It goes up with the first link, and before it.
    func setDoor(_ door: RoomDoor, of room: Room) {
        guard let me = state.me, members(of: room).count <= 1,
              let i = state.rooms.firstIndex(where: { $0.id == room.id }), state.rooms[i].door != door
        else { return }
        state.rooms[i].door = door
        state.rooms[i].leaderID = door == .leader ? me.id : nil
        state.doorsNotYetSet.insert(room.id)
        persist()
    }

    /// The door, said to the backend if it has not heard it. Throws when it
    /// could not be, so that no link follows it.
    private func sayDoor(of roomID: UUID, on remote: RemoteSync) async throws {
        guard state.doorsNotYetSet.contains(roomID),
              let door = state.rooms.first(where: { $0.id == roomID })?.door
        else { return }
        do {
            try await remote.setDoor(door, of: roomID)
        } catch SupabaseError.http(404, _) where door == .one {
            // A project without doors: this is what every link does there.
        } catch SupabaseError.http(_, let body) where body.contains("not_yours") {
            // Somebody was here before you, and the next pull says how it is.
        }
        guard state.rooms.first(where: { $0.id == roomID })?.door == door else { return }
        state.doorsNotYetSet.remove(roomID)
        persist()
    }

    /// Whether a link into this room can leave the phone: not before the
    /// backend knows what the link should do.
    func linkIsReady(_ room: Room) -> Bool {
        remote == nil || !state.doorsNotYetSet.contains(room.id)
    }

    /// Whether you hand out the link here, and answer those who ask.
    func mayLetIn(_ room: Room) -> Bool {
        guard let me = state.me else { return false }
        return RoomDoor.mayLetIn(me.id, to: room, members: members(of: room))
    }

    func mayRemove(_ person: UUID, from room: Room) -> Bool {
        guard serverDoors, let me = state.me else { return false }
        return RoomDoor.mayRemove(person, by: me.id, from: room, members: members(of: room))
    }

    /// A new link, and every one before it ended.
    func renewInvite(for room: Room) async throws -> Invite {
        guard let remote, remote.isSignedIn else { throw SupabaseError.notSignedIn }
        try await remote.endLinks(into: room.id)
        linksEnded(into: room.id)
        return createInvite(for: room)
    }

    private func linksEnded(into roomID: UUID) {
        let now = Date()
        for i in state.invites.indices where state.invites[i].roomID == roomID && state.invites[i].expiresAt > now {
            let ended = state.invites[i].id
            state.invites[i].expiresAt = now
            state.invitesNotYetPushed.remove(ended)
        }
        persist()
    }

    /// Taking someone out: the wrong person used the link, or it is time.
    /// The links end with it, or they would be back in a minute.
    func remove(_ person: UUID, from room: Room, andWhatTheyLeft: Bool) async throws {
        guard let remote, remote.isSignedIn else { throw SupabaseError.notSignedIn }
        try await remote.remove(person: person, from: room.id, andWhatTheyLeft: andWhatTheyLeft)
        state.memberships.removeAll { $0.roomID == room.id && $0.personID == person }
        linksEnded(into: room.id)
        await presence.announceChange()
        await refreshFromRemote()
    }

    /// Who has arrived lately and you have not looked at, where the room is
    /// yours to keep.
    func newArrivals(in room: Room, now: Date = Date()) -> [Membership] {
        let members = members(of: room)
        return members.filter {
            mayRemove($0.personID, from: room) && !state.arrivalsSeen.contains($0.id)
                && now.timeIntervalSince($0.joinedAt) < 3 * 24 * 60 * 60
        }
    }

    func sawArrive(_ person: UUID, in room: Room) {
        guard let membership = membership(of: person, in: room.id),
              !state.arrivalsSeen.contains(membership.id)
        else { return }
        state.arrivalsSeen.insert(membership.id)
        persist()
    }

    /// Rooms you asked into and are in now, besides the one on screen.
    var roomsYouWereLetInto: [Room] {
        state.newlyIn.compactMap { room($0) }.filter { $0.id != currentRoom?.id }
    }

    /// Someone who came for a group, and has nothing of their own open,
    /// lands in it.
    private func landWhereYouWereLetIn() {
        guard let there = roomsYouWereLetInto.first else { return }
        if let here = currentRoom {
            guard members(of: here).count <= 1, !state.readings.contains(where: { $0.roomID == here.id }) else { return }
        }
        switchRoom(to: there.id)
    }

    /// What a merge says about who comes in. Not measured by the watermark,
    /// which is the newest note's: the first person to join a room usually
    /// arrives before there is one.
    private func whoCameIn(since before: AppState, into landed: inout Arrivals) {
        landed.letIn = state.newlyIn.filter { !before.newlyIn.contains($0) }
        // A link seats somebody only beside one person. Anyone after that
        // was let in, by somebody who knows.
        for room in before.rooms {
            let were = before.memberships.filter { $0.roomID == room.id }
            guard were.count == 1, were[0].personID == state.me?.id else { continue }
            landed.joined += state.memberships.filter {
                $0.roomID == room.id && $0.personID != state.me?.id && !letInHere.contains($0.personID)
            }
        }
        landed.asked = knocks.filter { knock in
            !state.asksTold.contains(knock.id) && (room(knock.roomID).map(mayLetIn) ?? false)
        }
        state.asksTold = Set(knocks.map(\.id))
    }

    // MARK: - Being found (A72)

    /// Asks into the rooms you are in, standing ones only, as the last pull
    /// had them. Never kept on the phone.
    private(set) var knocks: [Knock] = []
    /// The people you have blocked, once asked for.
    private(set) var blockedPeople: Set<UUID> = []

    var beingFound: BeingFound { state.beingFound }

    /// Whether the project has finding at all — the migration that brings
    /// it may land after a build that knows about it. Asked on each refresh
    /// until the answer is yes.
    private(set) var serverFinds = false

    /// Discovery runs through the backend and needs an account, and a
    /// project that has it: without all three its controls are absent
    /// rather than dead (§6.1).
    var discoveryAvailable: Bool { remote != nil && isSignedIn && serverFinds }

    /// "I am thirteen or older", said once.
    func sayThirteenOrOlder() {
        guard state.beingFound.saidThirteenAt == nil else { return }
        state.beingFound.saidThirteenAt = Date()
        persist()
        pushBeingFound()
    }

    func setFindable(_ findable: Bool) {
        guard !findable || state.beingFound.canBeFindable else { return }
        state.beingFound.findable = findable
        persist()
        pushBeingFound()
    }

    func setOwnLine(_ line: String?) {
        let cleaned = OwnLine.clean(line)
        guard cleaned != state.beingFound.line else { return }
        state.beingFound.line = cleaned
        persist()
        pushBeingFound()
    }

    private func pushBeingFound() {
        guard let me = state.me else { return }
        sayItAgainIfNeeded(me.id, .beingFound)
    }

    /// Whether this room can be found, from your side of it.
    func openness(of room: Room) -> RoomOpenness {
        guard let me = state.me else { return .closed }
        return RoomOpenness.of(members(of: room), me: me.id)
    }

    /// Your yes to the room being found, or your no. A yes alone opens
    /// nothing: the room opens once everyone in it has said yes.
    func setWouldOpen(_ wouldOpen: Bool, in room: Room) {
        guard let me = state.me,
              let i = state.memberships.firstIndex(where: { $0.roomID == room.id && $0.personID == me.id })
        else { return }
        state.memberships[i].wouldOpen = wouldOpen
        persist()
        let membership = state.memberships[i]
        sayItAgainIfNeeded(membership.id, .wouldOpen(membershipID: membership.id))
    }

    /// The room's one line, for the people who find it.
    func setLine(_ line: String?, of room: Room) {
        guard let i = state.rooms.firstIndex(where: { $0.id == room.id }) else { return }
        let cleaned = OwnLine.clean(line)
        guard cleaned != state.rooms[i].line else { return }
        state.rooms[i].line = cleaned
        persist()
        sayItAgainIfNeeded(room.id, .roomLine(roomID: room.id))
    }

    /// The standing asks into one room, oldest first.
    func knocks(on room: Room) -> [Knock] {
        Knock.standing(knocks.filter { $0.roomID == room.id }, at: Date())
    }

    /// Letting someone in. They arrive on the next pull, on every phone.
    func letIn(_ knock: Knock) async throws {
        guard let remote else { return }
        letInHere.insert(knock.person.id)
        try await remote.letIn(room: knock.roomID, person: knock.person.id)
        knocks.removeAll { $0.id == knock.id }
        await presence.announceChange()
        await refreshFromRemote()
        if let room = room(knock.roomID) { sawArrive(knock.person.id, in: room) }
    }

    /// "Not now": the ask is set down for the whole room. The asker is
    /// not told, and can ask again.
    func setDown(_ knock: Knock) {
        knocks.removeAll { $0.id == knock.id }
        guard let remote else { return }
        Task { try? await remote.setDownAsk(room: knock.roomID, person: knock.person.id) }
    }

    /// Open rooms by what someone typed: their words, and the books the
    /// words could mean. Nothing typed is every open room.
    func findRooms(matching query: String) async throws -> [OpenRoom] {
        guard let remote else { return [] }
        let words = OwnLine.clean(query)
        let books = BookSearch.books(matching: query)
        return try await remote.findRooms(words: words, books: books.isEmpty ? nil : books)
    }

    /// One open room, as it stands now. Nil when it is no longer open to
    /// you — closed, full of people who blocked you, or you are in it.
    func openRoom(_ id: UUID) async throws -> OpenRoom? {
        try await remote?.findRooms(room: id).first
    }

    /// The open rooms a findable person is in.
    func openRooms(of person: UUID) async throws -> [OpenRoom] {
        try await remote?.findRooms(person: person) ?? []
    }

    func findPeople(matching query: String) async throws -> [PublicFace] {
        guard let remote, let words = OwnLine.clean(query), words.count >= 2 else { return [] }
        return try await remote.findPeople(words: words)
    }

    /// Asking into a room. The database's word for why not becomes a
    /// sentence here, or nil when it was only the network.
    func askToJoin(_ room: OpenRoom, saying line: String?) async throws {
        guard let remote else { return }
        try await remote.askToJoin(room: room.id, said: line)
    }

    func takeBackAsk(_ room: OpenRoom) async throws {
        try await remote?.takeBackAsk(room: room.id)
    }

    /// What a refused ask says, from the database's own word for it.
    static func askRefusal(_ error: Error) -> String {
        if case SupabaseError.http(_, let body) = error {
            if body.contains("not_findable") { return Copy.askNeedsBeingFound }
            if body.contains("room_not_open") { return Copy.roomIsNotOpen }
            if body.contains("room_full") { return Copy.foundRoomIsFull }
            if body.contains("asked_enough") { return Copy.askedEnough }
            if body.contains("not_yours") { return Copy.onlyTheLeader }
            if body.contains("no_ask") { return Copy.askIsGone }
        }
        return Copy.serverUnreachable
    }

    func loadBlocked() async {
        guard let remote, let blocked = try? await remote.blocked() else { return }
        blockedPeople = Set(blocked)
    }

    /// Whom you have blocked, by the name you knew them by, for Being
    /// found's list. Someone blocked on another phone has no name here.
    var blockedList: [BlockedPerson] {
        blockedPeople
            .map { BlockedPerson(id: $0, name: state.blockedNames[$0] ?? Copy.someone) }
            .sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }
    }

    /// Blocking: the two of you stop seeing each other in every list, and
    /// neither can ask into the other's rooms. Neither is told.
    func block(_ face: PublicFace) async throws {
        guard let remote else { return }
        try await remote.block(face.id)
        blockedPeople.insert(face.id)
        state.blockedNames[face.id] = face.name
        persist()
        knocks.removeAll { $0.person.id == face.id }
    }

    func unblock(_ person: UUID) async throws {
        guard let remote else { return }
        try await remote.unblock(person)
        blockedPeople.remove(person)
        state.blockedNames.removeValue(forKey: person)
        persist()
    }

    /// Faces seen in finding, kept for this launch only: a stranger's face
    /// is not written to the phone.
    private var foundFaces: [UUID: UIImage] = [:]
    @ObservationIgnored private var foundFacesAsked: Set<UUID> = []

    /// A found person's face: theirs from your rooms if you share one, or
    /// the one fetched while finding.
    func face(of face: PublicFace) -> UIImage? {
        portraits[face.id] ?? foundFaces[face.id]
    }

    /// Fetch a found person's face, once a launch, when they have one.
    func lookAt(_ face: PublicFace) {
        guard face.portraitPath != nil, portraits[face.id] == nil,
              !foundFacesAsked.contains(face.id), let remote, remote.isSignedIn
        else { return }
        foundFacesAsked.insert(face.id)
        Task {
            let found = await remote.fetchPortrait(personID: face.id, ifNoneMatch: nil)
            guard case .changed(let data, _) = found, let image = UIImage(data: data) else { return }
            foundFaces[face.id] = image
        }
    }

    /// A report, for the people who run Ribbon.
    func report(person: UUID? = nil, room: UUID? = nil) async throws {
        try await remote?.report(person: person, room: room)
    }

    // MARK: - Closing a room (A73)

    /// Whether the project can close rooms at all, asked on each refresh
    /// until the answer is yes.
    private(set) var serverCloses = false

    /// Closing runs through the backend and needs an account, and a
    /// project that has it (§6.1: absent rather than dead).
    var closingAvailable: Bool { remote != nil && isSignedIn && serverCloses }

    /// Rooms that have closed, most recently first.
    var closedRooms: [Room] {
        state.closedRooms.sorted { ($0.closedAt ?? .distantPast) > ($1.closedAt ?? .distantPast) }
    }

    func closing(of room: Room) -> RoomClosing {
        guard let me = state.me else { return .open }
        return RoomClosing.of(room, members(of: room), me: me.id)
    }

    /// Whether the room has been quiet long enough that one request closes
    /// it, as far as this phone knows. The server has the last word.
    func isQuiet(_ room: Room, at now: Date = Date()) -> Bool {
        let heard = RoomSilence.lastHeard(
            room: room, memberships: state.memberships, readings: state.readings,
            notes: state.notes, highlights: state.highlights)
        return RoomSilence.isQuiet(lastHeard: heard, at: now)
    }

    /// Whether your yes closes the room as you say it — again, if you said
    /// it already and the room has since gone quiet, or the last person
    /// who had not said it has said it or left.
    func closesOnYourYes(_ room: Room) -> Bool {
        guard let me = state.me else { return false }
        return RoomClosing.closesOnYourYes(room, members(of: room), me: me.id, quiet: isQuiet(room))
    }

    /// The question asked before your yes: what it will do.
    func closeQuestion(for room: Room) -> String {
        if isQuiet(room) { return Copy.closeQuestionQuiet }
        return closesOnYourYes(room) ? Copy.closeQuestionNow : Copy.closeQuestion
    }

    /// Asking for the room to close. True when it closed, and then it has
    /// already left the room list by the time this returns.
    func askToClose(_ room: Room) async throws -> Bool {
        guard let remote, let me = state.me else { return false }
        let closed = try await remote.closeRoom(room.id)
        if let i = state.memberships.firstIndex(where: { $0.roomID == room.id && $0.personID == me.id }) {
            state.memberships[i].wouldClose = true
            persist()
        }
        await presence.announceChange()
        await refreshFromRemote()
        return closed
    }

    func takeBackClosing(_ room: Room) async throws {
        guard let remote, let me = state.me,
              let i = state.memberships.firstIndex(where: { $0.roomID == room.id && $0.personID == me.id })
        else { return }
        try await remote.takeBackClosing(state.memberships[i])
        state.memberships[i].wouldClose = false
        persist()
    }

    /// The room's whole shelf written to a file to hand on (§6.8): every
    /// book, note, mark and opened card, as plain text.
    func shelfFile(for room: Room) -> URL? {
        let readingIDs = Set(state.readings.filter { $0.roomID == room.id }.map(\.id))
        let title = displayName(of: room)
        let text = ShelfExport.text(
            title: title,
            readings: state.readings.filter { $0.roomID == room.id },
            notes: state.notes.filter { readingIDs.contains($0.readingID) },
            highlights: state.highlights.filter { readingIDs.contains($0.readingID) },
            cards: state.cards.filter { readingIDs.contains($0.readingID) },
            name: { [weak self] id in self?.person(id)?.name ?? Copy.someone },
            keptAt: Date(),
            timeZone: .current)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("shelves", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(ShelfExport.fileName(title: title))
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    // MARK: - The account and the room surface of sync (§6.10, S16)

    var isSignedIn: Bool { remote?.isSignedIn ?? false }
    var accountEmail: String? { remote?.email }

    func sendSignInCode(to email: String) async throws {
        guard let remote else { throw SupabaseError.notSignedIn }
        try await remote.sendCode(to: email)
    }

    /// Verifying the emailed code is account creation and sign-in both.
    /// The local person adopts the account's identity — one person, ever,
    /// even across the local-first-then-signed-in seam.
    func verifySignInCode(email: String, code: String) async throws {
        guard let remote else { throw SupabaseError.notSignedIn }
        let uid = try await remote.verify(email: email, code: code)
        await makeWay(for: uid)
        if state.me == nil {
            // Signing in before this device has a person: a new phone, or a
            // reinstall the Keychain didn't outlive. Carrying your room
            // between phones is the whole reason an account exists (§6.10),
            // and the account's own profile *is* the person — minting a
            // second local identity here and merging it afterwards is how a
            // person ends up with two of themselves.
            await restorePerson(from: uid)
        }
        adoptRemoteIdentity(uid)
        await reconcileOwnProfile()
        // Pull before push: a room this account left on another device is
        // removed by the merge, so the push can't quietly re-join it.
        await refreshFromRemote()
        await pushLocalGraph()
        RoomWatch.start()
        await registerForPush()
    }

    /// The account's profile, made this device's person. Nil means an
    /// account with no profile yet — an email that was verified and never
    /// finished onboarding — and there is nothing to restore, so the caller
    /// asks for a name as it would have anyway.
    private func restorePerson(from uid: UUID) async {
        guard let remote, let row = try? await remote.fetchOwnProfile() else { return }
        state.me = Person(
            id: uid, name: row.name, portraitPath: nil,
            translation: TranslationID(rawValue: row.translation))
        persist()
        // The face is left to `reconcileOwnProfile`, which runs next and
        // asks the same question — fetching it here would download it twice.
    }

    /// The account is the elder truth: signing in on a fresh device must
    /// not upsert its just-typed defaults over the profile the room
    /// already knows. When the account has a profile, its name,
    /// translation and portrait win here; the push that follows then
    /// carries the reconciled values.
    private func reconcileOwnProfile() async {
        // try? flattens the optionals: nil is "no profile" and "couldn't
        // ask" alike, and both mean this device's values stand.
        guard let remote, let row = try? await remote.fetchOwnProfile(),
              var me = state.me
        else { return }
        me.name = row.name
        me.translation = TranslationID(rawValue: row.translation)
        state.me = me
        // Being found (A72): the account's choice, unless this phone's is
        // still on its way. Nil is a project without the columns.
        if let findable = row.findable, state.unsaid[me.id] == nil {
            state.beingFound = BeingFound(
                findable: findable, line: row.line, saidThirteenAt: row.thirteenOrOlderAt)
        }
        if row.portraitPath != nil { refreshPortrait(me.id) }
        persist()
    }

    /// Whether a passkey is worth offering here: the platform can run the
    /// ceremony, there is a backend to run it against, and that backend has
    /// passkeys switched on (A47). Where any is false the control is absent
    /// rather than dead (§6.1).
    var passkeysAvailable: Bool { remote != nil && Passkeys.isAvailable && remote?.passkeysEnabled == true }

    /// Adding one needs a Supabase session of its own: a browser sign-in
    /// has no account there to attach the passkey to.
    var canAddAPasskey: Bool { passkeysAvailable && isSignedIn && remote?.signedInWithAuth0 == false }

    /// Add a passkey to the account that is signed in (§6.10). An addition,
    /// never a replacement: the emailed code stays the way in.
    func registerPasskey() async throws {
        guard let remote, remote.isSignedIn, let anchor = keyWindowAnchor() else { return }
        try await remote.registerPasskey(anchor: anchor)
    }

    /// Sign in with a passkey. The whole of `verifySignInCode` after the
    /// code, because after the session it is the same thread: adopt the
    /// account, restore the person if this device has none, pull, push.
    var auth0Available: Bool {
        remote != nil && Auth0Config.isConfigured
    }

    func signInWithPasskey() async throws {
        guard let remote, let anchor = keyWindowAnchor() else { throw SupabaseError.notSignedIn }
        let uid = try await remote.signInWithPasskey(anchor: anchor)
        await makeWay(for: uid)
        if state.me == nil {
            await restorePerson(from: uid)
        }
        adoptRemoteIdentity(uid)
        await reconcileOwnProfile()
        await refreshFromRemote()
        await pushLocalGraph()
        RoomWatch.start()
        await registerForPush()
    }

    /// Sign in using Auth0 Universal Login. Adopts the deterministic user UUID,
    /// restores/creates the profile, and starts real-time sync.
    func signInWithAuth0() async throws {
        guard let remote, let anchor = keyWindowAnchor() else { throw SupabaseError.notSignedIn }
        let user = try await Auth0Service.login(anchor: anchor)
        let uid = try await remote.signInWithAuth0(
            idToken: user.idToken,
            userUUID: user.userUUID,
            email: user.email,
            refreshToken: user.refreshToken
        )
        await makeWay(for: uid)
        if state.me == nil {
            await restorePerson(from: uid)
        }
        adoptRemoteIdentity(uid)
        await reconcileOwnProfile()
        await refreshFromRemote()
        await pushLocalGraph()
        RoomWatch.start()
        await registerForPush()
    }

    /// Sign out (A83): what this phone still owes the account goes up, and
    /// then the person goes from the phone with the session. It used to drop
    /// the session alone, so the name and the group stayed on the screen and
    /// nothing looked signed out.
    ///
    /// False when something could not be sent, and nothing was done: the
    /// caller asks, and calls again with `leavingUnsent`.
    func signOut(leavingUnsent: Bool = false) async -> Bool {
        if !leavingUnsent {
            await refreshFromRemote()
            if owesTheAccount { return false }
        }
        await forgetPush()
        await remote?.signOut()
        clearThisPhone()
        // Nobody here to be present: the room's line is put down.
        await openRoomChannel()
        return true
    }

    /// Whether anything said here has not reached the account.
    private var owesTheAccount: Bool {
        !pendingRoomPushes.isEmpty || !pendingNotePushes.isEmpty || !pendingNoteDeletes.isEmpty
            || !pendingHighlightDeletes.isEmpty || !state.pendingExchangeDeletes.isEmpty || !unsaid.isEmpty
            || !state.invitesNotYetPushed.isDisjoint(with: state.invitesHandedOut)
    }

    /// Before an account is adopted: if this phone holds a different
    /// account's things, they go first (A83). Without this they were given
    /// the new account's id and pushed as theirs. A person who has never had
    /// an account keeps everything, and it becomes the account's.
    ///
    /// Who they are is asked for first, so that one person becomes the other
    /// in a single step: with nobody here for a moment, the four questions
    /// would come up over whatever they were signing in from.
    private func makeWay(for uid: UUID) async {
        if PhoneHolder.makesWay(for: uid, held: state.accountID) {
            let row = try? await remote?.fetchOwnProfile()
            clearThisPhone()
            if let row {
                state.me = Person(
                    id: uid, name: row.name, portraitPath: nil,
                    translation: TranslationID(rawValue: row.translation))
            }
        }
        state.accountID = uid
        persist()
    }

    /// The person gone from this phone, and what is the phone's own kept:
    /// how the page is set, and what it has already shown or asked.
    private func clearThisPhone() {
        let recordings = state.notes.compactMap(\.audioPath)
        Task { [store] in
            for path in recordings {
                try? FileManager.default.removeItem(at: await store.audioFileURL(path))
            }
        }
        var clean = AppState()
        clean.settings = state.settings
        clean.whatsNewSeen = state.whatsNewSeen
        clean.hasSeenNewLook = state.hasSeenNewLook
        clean.hasSeenMarginHint = state.hasSeenMarginHint
        clean.hasPulledTheFire = state.hasPulledTheFire
        clean.hasAskedAboutNotifications = state.hasAskedAboutNotifications
        state = clean
        portraits = [:]
        persist()
        Notifications.forgetReminders()
        RoomWatch.stop()
        refreshWidget()
    }

    // MARK: - The widgets (S24)

    /// What the widgets draw: the current room's open book and its fire, and
    /// small copies of the room's faces for the Live Activity. Written when
    /// the app goes away and after every pull — the home screen cannot be
    /// seen while the app is open, so there is nothing to keep current then.
    func refreshWidget() {
        let room = currentRoom
        let reading = room.flatMap { openReading(in: $0) }
        LiveReading.updateWidget(
            room: room, reading: reading,
            banked: room.map { quietDays(for: $0).bankedIntervals } ?? [])
        LiveReading.keepPortraits(portraits)
    }

    // MARK: - Push (S19)

    /// Tell the server about this phone — the token, every room's switches,
    /// the quiet hours and the zone they are kept in. At launch, on every
    /// return to the foreground (a new zone, a new token), after the one
    /// ask, and when a switch changes. Nothing is sent until notifications
    /// are allowed: a phone that said no is not on anybody's list.
    func registerForPush() async {
        guard let remote, remote.isSignedIn, Notifications.allowed else { return }
        Push.requestToken()
        await Push.learnWhetherTheServerDelivers()
        guard let token = Push.deviceToken else { return }
        var rooms: [UUID: RoomNotificationPrefs] = [:]
        for room in state.rooms { rooms[room.id] = notificationPrefs(for: room) }
        do {
            try await remote.registerPushDevice(
                token: token, environment: Push.environment,
                zone: TimeZone.current.identifier,
                quietFrom: state.settings.quietHoursStart,
                quietUntil: state.settings.quietHoursEnd,
                rooms: rooms, liveStart: LiveReading.startTokenIfAllowed)
            Push.registration(succeeded: true)
        } catch {
            Push.registration(succeeded: false)
        }
    }

    private var pushRegistration: Task<Void, Never>?

    /// A switch or the quiet hours changed. The server hears it once, a
    /// moment later, however many steps the stepper took on the way.
    private func pushSettingsChanged() {
        pushRegistration?.cancel()
        pushRegistration = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await self?.registerForPush()
        }
    }

    private func forgetPush() async {
        if let token = Push.deviceToken { await remote?.forgetPushDevice(token: token) }
        Push.forgotten()
    }

    /// The book on screen, whatever presence is saying about it — so that
    /// coming back to the app can say it again.
    private var bookOnScreen: Reading?
    /// The heartbeat, and the room it is telling — which is the room the
    /// book was in, not whichever room is current by the time it stops.
    private var readingHeartbeat: (task: Task<Void, Never>, roomID: UUID, readingID: UUID)?

    /// The reading screen appeared. Presence is the socket's (§4.2); this is
    /// the same fact told to the server, for the phones the socket cannot
    /// reach — "Ruth is reading Mark", and the Live Activity (S24).
    func bookAppeared(_ reading: Reading) {
        bookOnScreen = reading
        sayImReading()
    }

    /// Another book has opened over this one, and speaks for you now.
    func isUnderAnother(_ reading: Reading) -> Bool {
        bookOnScreen.map { $0.id != reading.id } ?? false
    }

    func bookDisappeared(_ reading: Reading) {
        guard !isUnderAnother(reading) else { return }
        bookOnScreen = nil
        sayIveLeft()
    }

    /// Said on opening and every ten minutes while the book stays open, and
    /// never while reading quietly, which is the whole of what reading
    /// quietly means. The repeats keep the Live Activity from going stale;
    /// only an arrival is ever said aloud.
    func sayImReading() {
        guard let reading = bookOnScreen, !readingQuietly, !reading.isFinished,
              let remote, remote.isSignedIn
        else { return }
        // Already saying it: a glance at Control Center is not an arrival.
        if readingHeartbeat?.readingID == reading.id { return }
        readingHeartbeat?.task.cancel()
        let heartbeat = Task {
            while !Task.isCancelled {
                try? await remote.iAmReading(room: reading.roomID, reading: reading.id)
                try? await Task.sleep(for: .seconds(600))
            }
        }
        readingHeartbeat = (heartbeat, reading.roomID, reading.id)
    }

    /// The book closed, reading turned quiet, or the app went away: the
    /// Live Activity on the other phones ends.
    func sayIveLeft() {
        guard let heartbeat = readingHeartbeat else { return }
        heartbeat.task.cancel()
        readingHeartbeat = nil
        guard let remote, remote.isSignedIn else { return }
        Task { try? await remote.iHaveLeft(room: heartbeat.roomID) }
    }

    /// Thinking of you (§4.3). The socket carries the touch to a phone in
    /// the room; the server carries the name to one that is not.
    func thinkOf(_ personID: UUID) {
        Task { await presence.sendThinkingOfYou(to: personID) }
        guard let remote, remote.isSignedIn, let room = currentRoom else { return }
        Task { try? await remote.thinkOf(room: room.id, person: personID) }
    }

    /// A person exists once, ever. Before sign-in their id was minted on
    /// this device; the account's id replaces it everywhere it appears.
    /// (The fuel window's person ids age out on their own within ~36 h —
    /// at worst a just-adopted fire counts its own reader twice, briefly.)
    private func adoptRemoteIdentity(_ uid: UUID) {
        guard var me = state.me, me.id != uid else { return }
        let old = me.id
        me.id = uid
        state.me = me
        if let image = portraits.removeValue(forKey: old) { portraits[uid] = image }
        for i in state.memberships.indices where state.memberships[i].personID == old {
            state.memberships[i].personID = uid
        }
        for i in state.notes.indices {
            if state.notes[i].authorID == old { state.notes[i].authorID = uid }
            if state.notes[i].foundBy.remove(old) != nil { state.notes[i].foundBy.insert(uid) }
        }
        for i in state.highlights.indices where state.highlights[i].authorID == old {
            state.highlights[i].authorID = uid
        }
        for i in state.positions.indices where state.positions[i].personID == old {
            state.positions[i].personID = uid
        }
        for i in state.quietDays.indices where state.quietDays[i].personID == old {
            state.quietDays[i].personID = uid
        }
        for i in state.rooms.indices where state.rooms[i].leaderID == old {
            state.rooms[i].leaderID = uid
        }
        for i in state.invites.indices where state.invites[i].createdBy == old {
            state.invites[i].createdBy = uid
        }
        for i in state.ribbons.indices where state.ribbons[i].personID == old {
            state.ribbons[i].personID = uid
        }
        for i in state.cards.indices {
            if let ans = state.cards[i].answers.removeValue(forKey: old) {
                state.cards[i].answers[uid] = ans
            }
        }
        persist()
    }

    /// Everything this device can honestly claim on the backend: my
    /// profile and portrait, my rooms and membership, live invites, the
    /// readings and their fires, my quiet days, notes, highlights, positions, and reflection cards.
    func pushLocalGraph() async {
        guard let remote, remote.isSignedIn, let me = state.me else { return }
        var portraitData: Data?
        if let path = me.portraitPath {
            portraitData = try? Data(contentsOf: await store.portraitFileURL(path))
        }
        try? await remote.push(profile: me, portraitData: portraitData)
        for room in state.rooms {
            try? await remote.push(room: room)
            if let mine = myMembership(in: room) {
                try? await remote.push(membership: mine)
            }
            try? await sayDoor(of: room.id, on: remote)
            for invite in state.invites
            where invite.roomID == room.id && invite.createdBy == me.id
                && invite.expiresAt > Date() && linkIsReady(room) {
                try? await remote.push(invite: invite)
            }
            for reading in state.readings where reading.roomID == room.id {
                try? await remote.push(reading: reading)
                for note in state.notes where note.readingID == reading.id && note.authorID == me.id {
                    var audioURL: URL?
                    if let audioPath = note.audioPath {
                        audioURL = await store.audioFileURL(audioPath)
                    }
                    try? await remote.push(note: note, fileURL: audioURL)
                }
                for hl in state.highlights where hl.readingID == reading.id && hl.authorID == me.id {
                    try? await remote.push(highlight: hl)
                }
                if let pos = state.positions.first(where: { $0.readingID == reading.id && $0.personID == me.id }) {
                    try? await remote.push(position: pos)
                }
                if let ribbon = state.ribbons.first(where: { $0.readingID == reading.id && $0.personID == me.id }) {
                    try? await remote.push(ribbon: ribbon)
                }
                for card in state.cards where card.readingID == reading.id {
                    try? await remote.push(card: card)
                    if let myAns = card.answers[me.id] {
                        try? await remote.push(cardAnswer: (cardID: card.id, personID: me.id, body: myAns))
                    }
                }
            }
            for day in quietDays(for: room) where day.personID == me.id {
                try? await remote.push(quietDay: day)
            }
        }
    }

    /// Pull every room I'm in and fold it into local state. Called on
    /// launch, on foreground, and after joining.
    @discardableResult
    func refreshFromRemote() async -> Arrivals {
        guard let remote, remote.isSignedIn else { return .none }
        let asker = remote.userID
        // Everything this phone still owes the backend goes first, so the
        // pull can't revert it (A36).
        for roomID in Array(pendingRoomPushes) {
            if let room = state.rooms.first(where: { $0.id == roomID }),
               (try? await remote.push(room: room)) != nil {
                pendingRoomPushes.remove(roomID)
            }
        }
        for (noteID, shape) in pendingNoteDeletes {
            if (try? await remote.deleteNote(id: noteID, readingID: shape.readingID, voice: shape.voice)) != nil {
                pendingNoteDeletes.removeValue(forKey: noteID)
            }
        }
        // Embers taken off the shelf, asked again (I47). Kept as owed until
        // a pull is seen without them: a delete the backend's rules refuse
        // still answers as if it had gone.
        for readingID in pendingReadingDeletes {
            try? await remote.deleteReading(id: readingID)
        }
        for noteID in Array(pendingNotePushes) {
            guard let note = state.notes.first(where: { $0.id == noteID }) else {
                pendingNotePushes.remove(noteID)
                continue
            }
            var audioURL: URL?
            if let path = note.audioPath { audioURL = await store.audioFileURL(path) }
            if (try? await remote.push(note: note, fileURL: audioURL)) != nil {
                pendingNotePushes.remove(noteID)
                markNoteSent(noteID)
            }
        }
        for highlightID in Array(pendingHighlightDeletes) {
            if (try? await remote.deleteHighlight(id: highlightID)) != nil {
                pendingHighlightDeletes.remove(highlightID)
            }
        }
        for id in Array(state.pendingExchangeDeletes) {
            if (try? await remote.deleteExchange(id: id)) != nil {
                state.pendingExchangeDeletes.remove(id)
                persist()
            }
        }
        for (key, write) in unsaid {
            if (try? await perform(write, on: remote)) != nil {
                unsaid.removeValue(forKey: key)
            }
        }
        for inviteID in Array(state.invitesNotYetPushed) {
            guard let invite = state.invites.first(where: { $0.id == inviteID }),
                  let room = state.rooms.first(where: { $0.id == invite.roomID })
            else {
                state.invitesNotYetPushed.remove(inviteID)
                persist()
                continue
            }
            await pushInviteIfNeeded(invite, for: room)
        }
        if !serverFinds, let there = await remote.findingIsThere() {
            serverFinds = there
        }
        if !serverCloses, let there = await remote.closingIsThere() {
            serverCloses = there
        }
        if !serverCardsByTheRoom, let there = await remote.roomCardsAreThere() {
            serverCardsByTheRoom = there
        }
        if !serverExchanges, let there = await remote.exchangesAreThere() {
            serverExchanges = there
        }
        if !serverDoors, let there = await remote.doorsAreThere() {
            serverDoors = there
        }
        let pull = liveRows.pullBegins()
        // Nor folded in for somebody who signed out while it was coming (A83).
        guard let graph = try? await remote.pullRooms(), remote.userID == asker else { return .none }
        let landed = merge(graph, pull: pull)
        announce(landed)
        landWhereYouWereLetIn()
        refreshWidget()
        return landed
    }

    /// What a merge brought that somebody might be told about (S19).
    struct Arrivals {
        var notes: [UUID: [Note]] = [:]
        var cardsOpened: [UUID: [ReflectionCard]] = [:]
        var finished: [UUID: [Reading]] = [:]
        /// Who comes in (A79): someone on your link, asks into your rooms,
        /// and the rooms you were let into.
        var joined: [Membership] = []
        var asked: [Knock] = []
        var letIn: [UUID] = []
        var isEmpty: Bool {
            notes.isEmpty && cardsOpened.isEmpty && finished.isEmpty
                && joined.isEmpty && asked.isEmpty && letIn.isEmpty
        }
        static let none = Arrivals()
    }

    /// The posts, gated (S19). Notes are grouped by author: one post per
    /// person, naming the verse for one note and only the person for
    /// several — never how many.
    private func announce(_ arrivals: Arrivals) {
        // While the server is delivering, every one of these has already
        // arrived as a push, the moment its row was written. The watermark
        // still moves; the phone just does not say it again.
        guard !arrivals.isEmpty, Notifications.allowed, !Push.delivering else { return }
        let settings = state.settings
        func gate(_ kind: NotificationKind, _ roomID: UUID) -> Bool {
            guard let room = state.rooms.first(where: { $0.id == roomID }) else { return false }
            return Notifications.shouldPost(
                kind: kind, roomID: roomID, prefs: notificationPrefs(for: room),
                settings: settings, visibleRoomID: visibleRoomID)
        }
        for (roomID, notes) in arrivals.notes where gate(.notesLeft, roomID) {
            for (authorID, theirs) in Dictionary(grouping: notes, by: \.authorID) {
                guard let name = person(authorID)?.name,
                      let newest = theirs.max(by: { $0.createdAt < $1.createdAt })
                else { continue }
                Notifications.post(
                    id: Notifications.id(roomID: roomID, kind: .notesLeft, author: authorID), kind: .notesLeft,
                    line: notesLeftLine(name: name, verse: newest.verse, several: theirs.count > 1),
                    to: .verse(roomID: roomID, readingID: newest.readingID, verse: newest.verse))
            }
        }
        for (roomID, cards) in arrivals.cardsOpened where gate(.cardsOpen, roomID) {
            guard let card = cards.first else { continue }
            Notifications.post(
                id: Notifications.id(roomID: roomID, kind: .cardsOpen), kind: .cardsOpen,
                line: Copy.notifCardsOpen,
                to: .cards(roomID: roomID, readingID: card.readingID, chapter: card.chapter))
        }
        for (roomID, readings) in arrivals.finished where gate(.bookFinished, roomID) {
            guard let reading = readings.last, let book = Bible.book(id: reading.bookID)?.name else { continue }
            Notifications.post(
                id: Notifications.id(roomID: roomID, kind: .bookFinished), kind: .bookFinished,
                line: Copy.notifFinished(book), title: Copy.aBookFinished,
                to: .room(roomID: roomID))
        }
        func say(_ line: String, in roomID: UUID, about id: UUID) {
            guard gate(.whoComesIn, roomID) else { return }
            Notifications.post(
                id: Notifications.id(roomID: roomID, kind: .whoComesIn, author: id), kind: .whoComesIn,
                line: line, to: .room(roomID: roomID))
        }
        for arrival in arrivals.joined {
            let name = person(arrival.personID)?.name ?? Copy.someone
            say(Copy.notifJoined(firstName(name)), in: arrival.roomID, about: arrival.personID)
        }
        for knock in arrivals.asked {
            say(Copy.notifAsked(firstName(knock.person.name)), in: knock.roomID, about: knock.person.id)
        }
        for roomID in arrivals.letIn {
            guard let room = room(roomID) else { continue }
            say(Copy.youreIn(displayName(of: room)), in: roomID, about: roomID)
        }
    }

    /// The difference a merge made, above the watermark. A nil watermark
    /// is a first merge, and a first merge says nothing.
    private func arrivals(before: AppState, after next: AppState) -> Arrivals {
        guard let me = next.me?.id, let watermark = before.notifiedThrough else { return .none }
        func roomOf(_ readingID: UUID) -> UUID? { next.readings.first { $0.id == readingID }?.roomID }
        let knownNotes = Set(before.notes.map(\.id))
        var notes: [UUID: [Note]] = [:]
        for note in next.notes
        where !knownNotes.contains(note.id) && note.authorID != me && !note.foundBy.contains(me) && note.createdAt > watermark {
            if let roomID = roomOf(note.readingID) { notes[roomID, default: []].append(note) }
        }
        let wasOpen = Set(before.cards.filter { $0.state == .open }.map(\.id))
        var cards: [UUID: [ReflectionCard]] = [:]
        for card in next.cards
        where card.state == .open && !wasOpen.contains(card.id) && (card.openedAt.map { $0 > watermark } ?? false) {
            if let roomID = roomOf(card.readingID) { cards[roomID, default: []].append(card) }
        }
        let wasFinished = Set(before.readings.filter { $0.finishedAt != nil }.map(\.id))
        var finished: [UUID: [Reading]] = [:]
        for reading in next.readings
        where (reading.finishedAt.map { $0 > watermark } ?? false) && !wasFinished.contains(reading.id) {
            finished[reading.roomID, default: []].append(reading)
        }
        return Arrivals(notes: notes, cardsOpened: cards, finished: finished)
    }

    private static func newestRow(in state: AppState) -> Date? {
        [state.notes.map(\.createdAt).max(),
         state.cards.compactMap(\.openedAt).max(),
         state.readings.compactMap(\.finishedAt).max()]
            .compactMap { $0 }.max()
    }

    /// Accepting an invite (S16): join on the backend and pull the room.
    /// The caller decides whether to land in it — a join whose screen was
    /// set down mid-flight still joins, but must not switch the room
    /// underneath whatever the person is doing now.
    ///
    /// Nil is a link that asks (A79): they have been asked, and you are not
    /// in the room until one of them lets you in.
    func joinRoom(inviteToken: UUID) async throws -> UUID? {
        guard let remote, remote.isSignedIn else { throw SupabaseError.notSignedIn }
        // This device's profile may be newer than the row the room can see,
        // so it goes up first: an ask is a name and a face.
        if let me = state.me {
            var portraitData: Data?
            if let path = me.portraitPath {
                portraitData = try? Data(contentsOf: await store.portraitFileURL(path))
            }
            try? await remote.push(profile: me, portraitData: portraitData)
        }
        let used = try await remote.useInvite(token: inviteToken)
        let roomID = used.roomId
        guard used.joined else {
            state.waitingOn.insert(roomID)
            persist()
            return nil
        }
        state.waitingOn.remove(roomID)
        await refreshFromRemote()
        await restoreInk(in: roomID)
        // Arriving is the news the room most wants: whoever invited you sees
        // you appear without putting their phone down and picking it up.
        await presence.announceChange()
        return roomID
    }

    func handleInviteURL(_ url: URL) {
        if let roomID = Self.roomID(from: url) {
            pendingDestination = .room(roomID: roomID)
            sentFromOutside()
            return
        }
        guard let token = Self.inviteToken(from: url) else { return }
        pendingInvite = PendingInvite(token: token)
        sentFromOutside()
    }

    /// ribbon://room/<id> — a tapped widget or Live Activity (S24) opens the
    /// room it was about.
    static func roomID(from url: URL) -> UUID? {
        guard url.scheme?.lowercased() == "ribbon", url.host()?.lowercased() == "room",
              let last = url.pathComponents.last
        else { return nil }
        return UUID(uuidString: last)
    }

    /// https://readribbon.app/i/<token> or ribbon://i/<token>.
    static func inviteToken(from url: URL) -> UUID? {
        let parts = url.pathComponents.filter { $0 != "/" }
        let host = url.host()?.lowercased().replacingOccurrences(of: "www.", with: "")
        guard host == "readribbon.app" || url.scheme?.lowercased() == "ribbon" else { return nil }
        guard parts.first == "i" || host == "i", let last = parts.last else { return nil }
        return UUID(uuidString: last)
    }

    /// The onboarding paste field takes whatever they have — the link, or
    /// just the code out of it.
    static func inviteToken(fromPasted text: String) -> UUID? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), let token = inviteToken(from: url) {
            return token
        }
        let pattern = "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"
        if let range = trimmed.range(of: pattern, options: .regularExpression) {
            return UUID(uuidString: String(trimmed[range]))
        }
        return nil
    }

    @discardableResult
    private func merge(_ graph: RoomGraph, pull: Int) -> Arrivals {
        guard let me = state.me else { return .none }
        let before = state
        // What the pull was too early to see, either way (A76).
        let landedSince = liveRows.landed(since: pull)
        let goneSince = liveRows.gone(since: pull)

        for row in graph.rooms {
            let translation = row.translation.map(TranslationID.init(rawValue:))
            // A closed room (A73) leaves the room list for the closed ones,
            // keeping what it was called; its shelf stays to be kept.
            if let closedAt = row.closedAt {
                var closed = state.rooms.first(where: { $0.id == row.id })
                    ?? state.closedRooms.first(where: { $0.id == row.id })
                    ?? Room(id: row.id, name: row.name, createdAt: row.createdAt, isPaused: row.isPaused,
                            translation: translation ?? .bsb, line: row.line)
                closed.name = row.name
                closed.closedAt = closedAt
                state.rooms.removeAll { $0.id == row.id }
                if let i = state.closedRooms.firstIndex(where: { $0.id == row.id }) {
                    state.closedRooms[i] = closed
                } else {
                    state.closedRooms.append(closed)
                }
                continue
            }
            if let i = state.rooms.firstIndex(where: { $0.id == row.id }) {
                // Remote wins on the multi-author name and version — except
                // over a local change that hasn't landed there yet. The
                // version is kept for the builds that still read it; it
                // moves nobody's page here (A60).
                if !pendingRoomPushes.contains(row.id) {
                    state.rooms[i].name = row.name
                    state.rooms[i].translation = translation ?? state.rooms[i].translation
                }
                // The room's line (A72), unless this phone's is still on
                // its way up.
                if state.unsaid[row.id] == nil {
                    state.rooms[i].line = row.line
                }
                state.rooms[i].isPaused = row.isPaused
                // Its door (A79), unless the one chosen here has not
                // landed. Nil is a project without doors.
                if !state.doorsNotYetSet.contains(row.id), let door = row.door.flatMap(RoomDoor.init(rawValue:)) {
                    state.rooms[i].door = door
                    state.rooms[i].leaderID = row.leaderId
                }
            } else {
                state.rooms.append(
                    Room(id: row.id, name: row.name, createdAt: row.createdAt, isPaused: row.isPaused,
                         translation: translation ?? .bsb, line: row.line,
                         door: row.door.flatMap(RoomDoor.init(rawValue:)) ?? .one, leaderID: row.leaderId))
                // Let in since you asked (A79).
                if state.waitingOn.remove(row.id) != nil { state.newlyIn.append(row.id) }
            }
        }

        for row in graph.memberships {
            let ink = row.ink.flatMap(Ink.init(rawValue:))
            if let i = state.memberships.firstIndex(where: {
                $0.roomID == row.roomId && $0.personID == row.personId
            }) {
                // My ink is authored here; everyone else's is authored
                // there.
                if row.personId != me.id { state.memberships[i].ink = ink }
                state.memberships[i].joinedAt = row.joinedAt
                // Everyone's yes to the room being found (A72) — mine too,
                // said on another phone, unless this one's is still on its
                // way. Nil is a project without the column: nothing said.
                if let wouldOpen = row.wouldOpen,
                   state.unsaid[state.memberships[i].id] == nil {
                    state.memberships[i].wouldOpen = wouldOpen
                }
                // Requests to close (A73) are said straight to the server,
                // never queued, so the server's word is the word.
                if let wouldClose = row.wouldClose {
                    state.memberships[i].wouldClose = wouldClose
                }
            } else {
                state.memberships.append(Membership(
                    id: row.id, roomID: row.roomId, personID: row.personId,
                    ink: ink, joinedAt: row.joinedAt, wouldOpen: row.wouldOpen ?? false,
                    wouldClose: row.wouldClose ?? false))
            }
        }
        // Departures propagate: a membership the backend no longer has is
        // gone here too. Mine stays within a pulled room — leaving already
        // removed it locally, and a pull racing my own join must not undo
        // the join.
        let pulledRooms = Set(graph.rooms.map(\.id))
        state.memberships.removeAll { membership in
            membership.personID != me.id
                && pulledRooms.contains(membership.roomID)
                && !graph.memberships.contains {
                    $0.roomId == membership.roomID && $0.personId == membership.personID
                }
        }
        // My own departures, made on another device: a room the backend
        // shared with other people that no longer lists me doesn't come
        // back in the pull at all. A room of one stays — it may simply
        // never have been pushed.
        let departedRooms = state.rooms.filter { room in
            !pulledRooms.contains(room.id)
                && members(of: room).contains { $0.personID != me.id }
        }.map(\.id)
        if !departedRooms.isEmpty {
            let departed = Set(departedRooms)
            state.rooms.removeAll { departed.contains($0.id) }
            state.memberships.removeAll { departed.contains($0.roomID) }
            state.invites.removeAll { departed.contains($0.roomID) }
            if let current = state.currentRoomID, departed.contains(current) {
                state.currentRoomID = state.rooms.first?.id
            }
        }

        for row in graph.profiles {
            // Your own row is here too, and its face is asked about on the
            // same terms: a face changed on your other phone has to reach
            // this one, and only the object's tag can say that it did.
            if row.portraitPath != nil { refreshPortrait(row.id) }
            guard row.id != me.id else { continue }
            let translation = TranslationID(rawValue: row.translation)
            var person = state.people[row.id]
                ?? Person(id: row.id, name: row.name, translation: translation)
            person.name = row.name
            person.translation = translation
            state.people[row.id] = person
        }

        // The room on screen may just have closed (A73): the next open one
        // takes its place.
        if let current = state.currentRoomID, !state.rooms.contains(where: { $0.id == current }) {
            state.currentRoomID = state.rooms.first?.id
        }

        // Asks into my rooms (A72): not kept on the phone, only shown, and
        // only while they stand.
        knocks = Knock.standing(graph.knocks.compactMap(\.knock), at: Date())

        for row in graph.invites {
            // The link is the room's, not the device's: a live invite the
            // backend already has is the one this phone hands out too, so a
            // room does not accumulate a link per phone (S15).
            let invite = Invite(
                id: row.id, roomID: row.roomId, createdBy: row.createdBy,
                createdAt: row.createdAt, expiresAt: row.expiresAt)
            if let i = state.invites.firstIndex(where: { $0.id == row.id }) {
                state.invites[i] = invite
            } else {
                state.invites.append(invite)
            }
        }
        // An invite the backend no longer has (the room went, or it aged
        // out of a prune) must not go on being offered from here.
        let pulledInvites = Set(graph.invites.map(\.id))
        // Read out of `state` before the removal starts, never inside it:
        // `removeAll` holds `state` for writing for as long as the closure
        // runs, and reading `state` from within that closure is two
        // overlapping accesses to one property, which traps (A52).
        let notYetPushed = state.invitesNotYetPushed
        state.invites.removeAll { invite in
            pulledRooms.contains(invite.roomID)
                && !pulledInvites.contains(invite.id)
                && !notYetPushed.contains(invite.id)
        }

        for row in graph.quietDays {
            guard !state.quietDays.contains(where: {
                $0.roomID == row.roomId && $0.personID == row.personId && $0.localDate == row.localDate
            }) else { continue }
            state.quietDays.append(QuietDay(
                id: row.id, roomID: row.roomId, personID: row.personId,
                localDate: row.localDate, timeZoneID: row.timeZone, markedAt: row.markedAt))
        }

        let fires = Dictionary(uniqueKeysWithValues: graph.fires.map { ($0.readingId, $0) })
        let fuelByReading = Dictionary(grouping: graph.fuelEvents, by: \.readingId)
        for row in graph.readings {
            let events = (fuelByReading[row.id] ?? [])
                .map { FuelEvent(personID: $0.personId, at: $0.at) }
            if let i = state.readings.firstIndex(where: { $0.id == row.id }) {
                if state.readings[i].finishedAt == nil {
                    state.readings[i].finishedAt = row.finishedAt
                }
                state.readings[i].handiwork = Self.mergedHandiwork(
                    local: state.readings[i].handiwork, remote: fires[row.id], events: events)
                // Kept as the server has it, for the builds that still set
                // a page from it (A42). Nobody's page here reads it (A60).
                if !state.readings[i].isFinished, let translation = row.translation.map(TranslationID.init(rawValue:)) {
                    state.readings[i].translation = translation
                }
            } else {
                let scale = FireScale(rawValue: row.scale) ?? .medium
                var handiwork = Handiwork(scale: scale)
                if let fire = fires[row.id] {
                    handiwork = Handiwork(
                        scale: scale, coalDepth: fire.coalDepth,
                        lastFuelAt: fire.lastFuelAt, restartAt: fire.restartAt,
                        stateAtLastFuel: FireState(rawValue: fire.stateAtLastFuel) ?? .catching,
                        recentFuel: Self.pruned(events))
                }
                state.readings.append(Reading(
                    id: row.id, roomID: row.roomId, bookID: row.bookId,
                    startedAt: row.startedAt, finishedAt: row.finishedAt,
                    handiwork: handiwork,
                    translation: row.translation.map(TranslationID.init(rawValue:)) ?? .bsb))
            }
        }

        // Embers off the shelf (I47). One this phone took off stays off,
        // whatever the pull says, until the pull no longer has it; one the
        // backend no longer has — taken off on another phone — goes here
        // too. Only finished books, and only in rooms this pull answered
        // for: readings come down whole or not at all.
        let pulledReadingIDs = Set(graph.readings.map(\.id))
        let takingOff = pendingReadingDeletes
        let takenOffElsewhere = Set(state.readings.filter { reading in
            reading.isFinished && pulledRooms.contains(reading.roomID) && !pulledReadingIDs.contains(reading.id)
        }.map(\.id))
        let off = takingOff.union(takenOffElsewhere)
        if !off.isEmpty { forget(readings: off) }
        let letGo = takingOff.subtracting(pulledReadingIDs)
        if !letGo.isEmpty { pendingReadingDeletes.subtract(letGo) }

        // Notes. A note this phone is still deleting is not brought back;
        // one it is still editing keeps the local body (A36).
        for row in graph.notes where pendingNoteDeletes[row.id] == nil && !goneSince.contains(row.id) {
            // One that landed since is newer than this answer.
            if landedSince.contains(row.id), state.notes.contains(where: { $0.id == row.id }) { continue }
            land(row)
        }

        // Note founds
        for row in graph.noteFounds {
            if let i = state.notes.firstIndex(where: { $0.id == row.noteId }) {
                state.notes[i].foundBy.insert(row.personId)
            }
        }
        // A note the backend no longer has — taken back on another phone —
        // goes here too, but only against a complete answer, and never one
        // still on its way up from this phone.
        if graph.notesComplete {
            let pulledReadings = Set(graph.readings.map(\.id))
            let pulledNotes = Set(graph.notes.map(\.id))
            let gone = state.notes.filter { note in
                pulledReadings.contains(note.readingID) && !pulledNotes.contains(note.id)
                    && !note.isPending && !pendingNotePushes.contains(note.id)
                    && !landedSince.contains(note.id)
            }
            forgetNotes(gone)
        }

        // Highlights
        let marksBeingTakenBack = pendingHighlightDeletes
        for row in graph.highlights where !marksBeingTakenBack.contains(row.id) && !goneSince.contains(row.id) {
            land(row)
        }
        if graph.highlightsComplete {
            let pulledReadings = Set(graph.readings.map(\.id))
            let pulledHighlights = Set(graph.highlights.map(\.id))
            // Both of these read `state` through their getters, so both are
            // taken before the removal rather than inside it (A52).
            let stillGoingUp = pendingHighlightPushes
            let beingTakenBack = pendingHighlightDeletes
            state.highlights.removeAll { highlight in
                pulledReadings.contains(highlight.readingID) && !pulledHighlights.contains(highlight.id)
                    && !beingTakenBack.contains(highlight.id)
                    && !stillGoingUp.contains(highlight.id)
                    && !landedSince.contains(highlight.id)
            }
        }

        mergeExchanges(graph)

        // The ribbon: last placed wins.
        for row in graph.ribbons {
            let incoming = Ribbon(readingID: row.readingId, personID: row.personId, chapter: row.chapter, verse: row.verse, placedAt: row.placedAt)
            if let i = state.ribbons.firstIndex(where: { $0.readingID == row.readingId }) {
                if row.placedAt > state.ribbons[i].placedAt { state.ribbons[i] = incoming }
            } else {
                state.ribbons.append(incoming)
            }
        }

        // Positions
        for row in graph.positions {
            if let i = state.positions.firstIndex(where: { $0.readingID == row.readingId && $0.personID == row.personId }) {
                if row.updatedAt > state.positions[i].updatedAt {
                    state.positions[i].chapter = row.chapter
                    state.positions[i].verse = row.verse
                    state.positions[i].updatedAt = row.updatedAt
                }
            } else {
                state.positions.append(ReadingPosition(
                    readingID: row.readingId,
                    personID: row.personId,
                    chapter: row.chapter,
                    verse: row.verse,
                    updatedAt: row.updatedAt
                ))
            }
        }

        // Reflection Cards & Answers
        let answersByCard = Dictionary(grouping: graph.cardAnswers, by: \.cardId)
        for row in graph.cards {
            var answers: [UUID: String] = [:]
            if let remoteAnswers = answersByCard[row.id] {
                for a in remoteAnswers {
                    answers[a.personId] = a.body
                }
            }
            let remoteState = ChapterCards.state(stored: row.state) ?? .sealed
            if let i = state.cards.firstIndex(where: { $0.id == row.id }) {
                for (author, ans) in answers {
                    state.cards[i].answers[author] = ans
                }
                if remoteState == .open || remoteState == .setDown {
                    state.cards[i].state = remoteState
                }
                if row.openedAt != nil {
                    state.cards[i].openedAt = row.openedAt
                }
            } else {
                state.cards.append(ReflectionCard(
                    id: row.id,
                    readingID: row.readingId,
                    chapter: row.chapter,
                    question: row.question,
                    answers: answers,
                    state: remoteState,
                    openedAt: row.openedAt,
                    byTheRoom: row.byTheRoom ?? false,
                    writtenBy: row.writtenBy
                ))
            }
        }

        // Check if sealed cards have all answers
        for i in state.cards.indices where state.cards[i].state == .sealed {
            if let reading = state.readings.first(where: { $0.id == state.cards[i].readingID }),
               let room = state.rooms.first(where: { $0.id == reading.roomID }) {
                let roomMembers = members(of: room)
                if !roomMembers.isEmpty && roomMembers.allSatisfy({ state.cards[i].answers[$0.personID] != nil }) {
                    state.cards[i].state = .open
                    if state.cards[i].openedAt == nil {
                        state.cards[i].openedAt = Date()
                    }
                }
            }
        }

        // What arrived, then the watermark moves — whether or not anything
        // is said about it, so nothing is re-offered next time.
        var landed = arrivals(before: before, after: state)
        whoCameIn(since: before, into: &landed)
        state.notifiedThrough = Self.newestRow(in: state) ?? state.notifiedThrough
        persist()
        return landed
    }

    /// A note as the backend has it, put on this phone or brought up to
    /// date. Whoever calls has already left out one being taken back.
    private func land(_ row: RemoteSync.NoteRow) {
        let noteKind = NoteKind(rawValue: row.kind) ?? .written
        let verse = VerseAddress(bookID: row.bookId, chapter: row.chapter, verse: row.verse)
        let transcriptState: TranscriptState? = nil
        if let i = state.notes.firstIndex(where: { $0.id == row.id }) {
            let mine = pendingNotePushes.contains(row.id)
            if !mine { state.notes[i].body = row.body ?? state.notes[i].body }
            state.notes[i].waveform = row.waveform ?? state.notes[i].waveform
            state.notes[i].transcript = row.transcript ?? state.notes[i].transcript
            state.notes[i].audioPath = row.audioPath ?? state.notes[i].audioPath
            state.notes[i].isPending = mine
        } else {
            let note = Note(
                id: row.id,
                readingID: row.readingId,
                authorID: row.authorId,
                verse: verse,
                kind: noteKind,
                body: row.body,
                audioPath: row.audioPath,
                waveform: row.waveform,
                transcript: row.transcript,
                transcriptState: transcriptState,
                createdAt: row.createdAt,
                foundBy: [],
                isPending: false
            )
            state.notes.append(note)
            if noteKind == .voice, let audioPath = row.audioPath, let remote {
                Task {
                    let localURL = await self.store.audioFileURL(audioPath)
                    if !FileManager.default.fileExists(atPath: localURL.path) {
                        try? await remote.downloadAudio(readingID: row.readingId, noteID: row.id, to: localURL)
                    }
                }
            }
        }
    }

    /// Notes that are gone, and their recordings with them.
    private func forgetNotes(_ gone: [Note]) {
        guard !gone.isEmpty else { return }
        let goneIDs = Set(gone.map(\.id))
        state.notes.removeAll { goneIDs.contains($0.id) }
        let paths = gone.compactMap(\.audioPath)
        guard !paths.isEmpty else { return }
        Task { [store] in
            for path in paths {
                try? FileManager.default.removeItem(at: await store.audioFileURL(path))
            }
        }
    }

    /// A mark as the backend has it, put on this phone if it is new: a mark
    /// is made or taken back, never changed.
    private func land(_ row: RemoteSync.HighlightRow) {
        if !state.highlights.contains(where: { $0.id == row.id }) {
            let markedIn = row.charTranslation.map(TranslationID.init(rawValue:))
            // Offsets mean nothing without the version they were
            // measured in, and word positions nothing without the
            // numbering they count in (A60).
            let countedIn = row.wordsSource
            let range = VerseRange(
                bookID: row.bookId,
                chapter: row.chapter,
                startVerse: row.startVerse,
                endVerse: row.endVerse,
                startChar: markedIn == nil ? nil : row.startChar,
                endChar: markedIn == nil ? nil : row.endChar,
                charTranslation: markedIn,
                startWords: countedIn == nil ? nil : row.startWords,
                endWords: countedIn == nil ? nil : row.endWords,
                wordsSource: countedIn
            )
            let ink = Ink(rawValue: row.ink) ?? .ochre
            state.highlights.append(Highlight(
                id: row.id,
                readingID: row.readingId,
                authorID: row.authorId,
                range: range,
                ink: ink,
                createdAt: row.createdAt
            ))
        }
    }

    /// Two devices fed the same fire: keep the later feeding's read of
    /// the state, the deeper bed, and the union of the window's fuel — so
    /// a fire fed by two people on two phones still finds its way to
    /// steady on the next feeding.
    private static func mergedHandiwork(
        local: Handiwork, remote row: RemoteSync.FireRow?, events: [FuelEvent]
    ) -> Handiwork {
        var union = Set(local.recentFuel)
        union.formUnion(events)
        let localLast = local.lastFuelAt ?? .distantPast
        let remoteLast = row?.lastFuelAt ?? .distantPast
        let laterIsRemote = row != nil && remoteLast > localLast
        let last = max(localLast, remoteLast)
        return Handiwork(
            scale: local.scale,
            coalDepth: max(local.coalDepth, row?.coalDepth ?? 0),
            lastFuelAt: last == .distantPast ? nil : last,
            restartAt: laterIsRemote ? row?.restartAt : local.restartAt,
            stateAtLastFuel: laterIsRemote
                ? (FireState(rawValue: row?.stateAtLastFuel ?? "") ?? .catching)
                : local.stateAtLastFuel,
            recentFuel: pruned(Array(union)))
    }

    private static func pruned(_ events: [FuelEvent]) -> [FuelEvent] {
        let cutoff = Date().addingTimeInterval(-FireTuning.standard.fuelWindowHours * 3600)
        return events.filter { $0.at >= cutoff }.sorted { $0.at < $1.at }
    }

    /// When each face was last asked about, this launch. A conditional GET
    /// is cheap — a 304 with no body — but it is still a request, and the
    /// room refreshes on every foreground.
    private var portraitCheckedAt: [UUID: Date] = [:]

    /// How long a face is taken on trust before it is asked about again. A
    /// room holds six; this is a handful of tiny requests an hour, and the
    /// product's own pace says a new face can take a few minutes to arrive.
    private static let portraitRecheckInterval: TimeInterval = 15 * 60

    /// Ask whether this person's face has changed, and take it if it has.
    ///
    /// The old rule was "fetch it once, if this device has nothing" — which
    /// is why a changed face never travelled: every device that had already
    /// seen the old one kept it forever. Nothing on the profile row can say
    /// the object changed (the path is `<person id>.jpg`, always), so the
    /// object's own tag is asked instead.
    private func refreshPortrait(_ personID: UUID) {
        guard let remote, remote.isSignedIn else { return }
        if let last = portraitCheckedAt[personID],
           Date().timeIntervalSince(last) < Self.portraitRecheckInterval {
            return
        }
        portraitCheckedAt[personID] = Date()
        Task {
            let found = await remote.fetchPortrait(
                personID: personID, ifNoneMatch: state.portraitETags[personID])
            guard case .changed(let data, let etag) = found else { return }
            guard let path = try? await store.writePortrait(data, personID: personID) else { return }
            if state.me?.id == personID {
                state.me?.portraitPath = path
            } else {
                state.people[personID]?.portraitPath = path
            }
            state.portraitETags[personID] = etag
            if let image = UIImage(data: data) { portraits[personID] = image }
            persist()
        }
    }

    // MARK: - Portraits

    private func loadPortraits() async {
        var all = Array(state.people.values)
        if let me = state.me { all.append(me) }
        for person in all {
            guard let path = person.portraitPath else { continue }
            let url = await store.portraitFileURL(path)
            if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                portraits[person.id] = image
            }
        }
    }

    func setPortrait(_ data: Data) async {
        guard var me = state.me else { return }
        if let path = try? await store.writePortrait(data, personID: me.id) {
            me.portraitPath = path
            state.me = me
            if let image = UIImage(data: data) { portraits[me.id] = image }
            // This device is the truth for this face until the upload lands.
            // Without the hold-off a refresh a second later would fetch the
            // face being replaced and put it back.
            portraitCheckedAt[me.id] = Date()
            persist()
            pushProfileRemote(portraitData: data)
        }
    }
}

/// The colour your name is written in (I47): your picture's own, unless you
/// choose another — the page's ivory, or one of the inks. The owner asked
/// for *"customizing the color of your name"* once the room took it from
/// the picture. Kept on this phone: it is how your room greets you, and
/// nobody else sees it.
enum NameColour: Codable, Hashable {
    case picture
    case ivory
    case ink(Ink)
}

/// The colour of a portrait (I47): the colour that stands out in it, not
/// its average — an average of a face is the face, and the owner's green
/// came out tan (*"the photo highlight on my pfp is green"*). Skin is left
/// out wherever anything else has a real presence, the greys and the
/// blacks always; what is left is binned by hue, weighted by how strong
/// and how lit each pixel is, and the strongest bin's colour is held to a
/// lightness and a strength that read as a name on the room's dark.
enum PortraitTint {
    private static let side = 48
    private static let bins = 24

    static func of(_ image: UIImage) -> Color? {
        guard let cgImage = image.cgImage else { return nil }
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let context = CGContext(
            data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))

        var weight = [Double](repeating: 0, count: bins)
        var skin = [Bool](repeating: false, count: bins)
        var sumX = weight, sumY = weight, sumS = weight, sumB = weight
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let colour = UIColor(
                red: CGFloat(pixels[index]) / 255, green: CGFloat(pixels[index + 1]) / 255,
                blue: CGFloat(pixels[index + 2]) / 255, alpha: 1)
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            colour.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            guard s > 0.18, b > 0.12, b < 0.98 else { continue }
            let w = Double(s) * (0.35 + Double(b))
            let bin = min(Int(h * CGFloat(bins)), bins - 1)
            weight[bin] += w
            if h > 0.02 && h < 0.13 && s < 0.75 { skin[bin] = true }
            let angle = Double(h) * 2 * .pi
            sumX[bin] += cos(angle) * w
            sumY[bin] += sin(angle) * w
            sumS[bin] += Double(s) * w
            sumB[bin] += Double(b) * w
        }
        // Not skin, where something else is really there; skin otherwise.
        let others = weight.indices.filter { !skin[$0] && weight[$0] >= 3 }
        let candidates = others.isEmpty ? Array(weight.indices) : others
        guard let best = candidates.max(by: { weight[$0] < weight[$1] }), weight[best] > 0 else { return nil }
        var hue = atan2(sumY[best], sumX[best]) / (2 * .pi)
        if hue < 0 { hue += 1 }
        let saturation = sumS[best] / weight[best]
        let brightness = sumB[best] / weight[best]
        return Color(UIColor(
            hue: hue,
            saturation: min(max(saturation * 1.25, 0.38), 0.62),
            brightness: min(max(brightness * 1.5, 0.8), 0.92),
            alpha: 1))
    }
}
