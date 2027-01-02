#if DEBUG
import SwiftUI
import RibbonCore

// Pictures of the app, for looking at it without a phone (I48). A debug
// build launched with RIBBON_SCENE set opens straight on that screen, with
// a made-up group in it and no backend. The ios workflow photographs each
// one. None of this is in a release build.

enum SampleScene: String {
    case home, homeQuiet, homeEmpty, books, booksLower, search, book, saved, savedEmpty, together, togetherAlone, group
    case readingWith, fire, settings, ribbon, reading
    case selecting, hebrew, hebrewWord, openNote, listening, laid
    case onePage, turns, turnsTheirs, turnsSheet, turnsGroup
    case markSheet, noteSheet, catchNote, catchMark, catchWord, catchPrayer
    case tonightAsk, tonightInvited, pray, giveWord, words, talk, keepsake
    case welcome, name, who, them, begin, send, practice, passage
    case round, roundRibbon, roundHome, roundPlaces, roundEnd
    case roomPage, text, told, downloads, person, invite, newRoom, inkPicker
    case chapters, whereEveryone, jar, enterInvite, whatsNew, whatsNewAll, find, beingFound, question

    static var asked: SampleScene? {
        ProcessInfo.processInfo.environment["RIBBON_SCENE"].flatMap(SampleScene.init(rawValue:))
    }
}

extension AppModel {
    static func sample(_ scene: SampleScene) -> AppModel {
        var state = AppState()
        let day: TimeInterval = 86_400
        func ago(_ days: Double) -> Date { Date(timeIntervalSinceNow: -days * day) }
        let me = Person(name: "Daniel"), maya = Person(name: "Maya")
        let more = ["Theo", "Grace", "Sam", "Priya"].map { Person(name: $0) }
        let room = Room(createdAt: ago(60))
        let tuesday = Room(name: "Tuesday group", createdAt: ago(20))
        let onboarding: Set<SampleScene> = [.welcome, .name]
        if !onboarding.contains(scene) { state.me = me }
        state.rooms = [.group, .turnsGroup].contains(scene) ? [tuesday, room] : [room, tuesday]
        state.currentRoomID = state.rooms[0].id
        for person in [maya] + more { state.people[person.id] = person }
        let alone: Set<SampleScene> = [.togetherAlone, .homeEmpty, .savedEmpty, .send, .practice, .who, .them, .begin]
        state.memberships = [Membership(roomID: room.id, personID: me.id, ink: .indigo, joinedAt: ago(60))]
        if !alone.contains(scene) {
            state.memberships.append(Membership(roomID: room.id, personID: maya.id, ink: .rose, joinedAt: ago(59)))
        }
        for (index, person) in ([me, maya] + more).enumerated() {
            state.memberships.append(Membership(
                roomID: tuesday.id, personID: person.id,
                ink: [.indigo, .rose, .jade, .ochre, .clay, .iris][index], joinedAt: ago(20 - Double(index))))
        }
        state.hasAskedAboutNotifications = true
        guard ![.homeEmpty, .savedEmpty].contains(scene) else {
            if scene == .savedEmpty {
                let begun = Reading(roomID: room.id, bookID: "RUT", startedAt: ago(1), handiwork: Handiwork(scale: .small))
                state.readings = [begun]
                state.positions = [ReadingPosition(readingID: begun.id, personID: me.id, chapter: 2, verse: 1, updatedAt: ago(1))]
            }
            return AppModel(state: state, store: LocalStore(), presence: LocalPresenceService())
        }
        func fire(_ book: String, _ fed: [(Person, Double)]) -> Handiwork {
            var made = Handiwork(scale: Bible.book(id: book)?.scale ?? .medium)
            for (who, when) in fed { made.feed(by: who.id, at: ago(when), bankedIntervals: []) }
            return made
        }
        let ruth = Reading(roomID: room.id, bookID: "RUT", startedAt: ago(6), handiwork: fire("RUT", [(maya, 0.9), (me, 0.6)]))
        let jonah = Reading(roomID: room.id, bookID: "JON", startedAt: ago(40), finishedAt: ago(30), handiwork: fire("JON", []))
        let mark = Reading(roomID: room.id, bookID: "MRK", startedAt: ago(29), finishedAt: ago(8), handiwork: fire("MRK", []))
        let philippians = Reading(roomID: tuesday.id, bookID: "PHP", startedAt: ago(9), handiwork: fire("PHP", [(maya, 0.4)]))
        state.readings = [jonah, mark, ruth, philippians]
        state.positions = [
            ReadingPosition(readingID: ruth.id, personID: me.id, chapter: 2, verse: 1, updatedAt: ago(0.6)),
            ReadingPosition(readingID: ruth.id, personID: maya.id, chapter: 2, verse: 12, updatedAt: ago(0.1)),
            ReadingPosition(readingID: philippians.id, personID: me.id, chapter: 1, verse: 1, updatedAt: ago(4)),
            ReadingPosition(readingID: philippians.id, personID: more[1].id, chapter: 2, verse: 3, updatedAt: ago(1)),
        ]
        func marked(_ reading: Reading, _ who: Person, _ chapter: Int, _ from: Int, _ to: Int, _ ink: Ink, _ when: Double) -> Highlight {
            Highlight(readingID: reading.id, authorID: who.id, range: VerseRange(
                bookID: reading.bookID, chapter: chapter, startVerse: from, endVerse: to), ink: ink, createdAt: ago(when))
        }
        state.highlights = [
            marked(ruth, maya, 1, 16, 16, .rose, 1), marked(ruth, me, 2, 12, 12, .ochre, 0.7),
            marked(jonah, me, 2, 2, 2, .teal, 33), marked(mark, maya, 9, 24, 24, .jade, 12),
            marked(ruth, maya, 2, 4, 4, .indigo, 0.5), marked(philippians, me, 1, 6, 6, .iris, 4),
        ]
        state.notes = [
            Note(readingID: ruth.id, authorID: maya.id, verse: VerseAddress(bookID: "RUT", chapter: 2, verse: 4),
                 kind: .written, body: "He greets them with a blessing before anything else.", createdAt: ago(0.5)),
            Note(readingID: ruth.id, authorID: me.id, verse: VerseAddress(bookID: "RUT", chapter: 1, verse: 16),
                 kind: .written, body: "This is the line I want at the front of the book.", createdAt: ago(1)),
            Note(readingID: mark.id, authorID: maya.id, verse: VerseAddress(bookID: "MRK", chapter: 4, verse: 39),
                 kind: .written, body: "I needed this one today.", createdAt: ago(20), foundBy: [me.id]),
        ]
        let hesed = GivenWord(
            text: "חֶסֶד", translit: "ḥesed", rendering: "kindness",
            meaning: "Loyal love that stays when it doesn't have to.", strongs: "H2617", isHebrew: true)
        let ruthMark = state.highlights[0], herNote = state.notes[0]
        state.exchanges = [
            Exchange(roomID: room.id, readingID: ruth.id, kind: .meToo, about: ruthMark.id, personID: me.id, createdAt: ago(0.9)),
            Exchange(roomID: room.id, readingID: ruth.id, kind: .talkLater, about: ruthMark.id, personID: maya.id, createdAt: ago(0.8)),
            Exchange(roomID: room.id, readingID: ruth.id, kind: .reply, about: ruthMark.id, personID: me.id,
                     body: "I keep coming back to this one.", createdAt: ago(0.7)),
            Exchange(roomID: room.id, readingID: ruth.id, kind: .talkLater, about: herNote.id, personID: me.id, createdAt: ago(0.3)),
            Exchange(roomID: room.id, readingID: ruth.id, kind: .word, personID: maya.id, toID: me.id,
                     verse: VerseAddress(bookID: "RUT", chapter: 1, verse: 8),
                     body: "This is what you did for me last winter.", word: hesed, createdAt: ago(0.2)),
            Exchange(roomID: room.id, kind: .prayer, personID: maya.id, body: "For my mum's appointment on Thursday.", createdAt: ago(0.1)),
        ]
        if scene != .tonightAsk {
            state.exchanges.append(Exchange(
                roomID: room.id, kind: .tonight, personID: maya.id,
                at: Date(timeIntervalSinceNow: 3 * 3600), createdAt: ago(0.05)))
        }
        if alone.contains(scene) { state.exchanges = [] }
        for room in state.rooms { state.caughtUp[room.id] = ago(2) }
        let model = AppModel(state: state, store: LocalStore(), presence: LocalPresenceService())
        if ![.homeQuiet, .togetherAlone, .send, .practice, .who, .them, .begin].contains(scene) {
            model.pretend(present: [PresentPerson(
                id: maya.id, name: "Maya", position: VerseAddress(bookID: "RUT", chapter: 2, verse: 12),
                scrollFraction: 0.4, isIdle: false,
                followingPersonID: scene == .onePage ? me.id : nil)])
        }
        return model
    }
}

struct SampleStage: View {
    let scene: SampleScene
    @State private var model: AppModel
    @State private var place: Place

    init(scene: SampleScene) {
        self.scene = scene
        _model = State(initialValue: AppModel.sample(scene))
        let opening: Place = switch scene {
        case .books, .booksLower, .search: .books
        case .saved, .savedEmpty, .words, .talk: .saved
        case .together, .togetherAlone, .group: .together
        default: .home
        }
        _place = State(initialValue: opening)
    }

    var body: some View {
        stage
            .environment(model)
            .environment(\.colorScheme, .dark)
            .preferredColorScheme(model.clockOver ?? model.clothUnderClock ? .light : .dark)
    }

    @ViewBuilder
    private var stage: some View {
        if let room = model.currentRoom {
            switch scene {
            case .home, .homeQuiet, .homeEmpty, .books, .booksLower, .search, .saved, .savedEmpty, .words, .talk, .together, .togetherAlone, .group:
                NavigationStack { shell(room) }
            case .book: over(room) { BookSheet(room: room, book: Bible.book(id: "RUT")!) { _ in } }
            case .readingWith: over(room) { ReadingWithSheet() }
            case .fire: over(room) { FireSheet(room: room, reading: model.openReading(in: room)!) }
            case .ribbon: over(room) { YourRibbonSheet(room: room) }
            case .passage: over(room) { PassageSheet { _ in } }
            case .settings:
                NavigationStack {
                    SettingsScreen(
                        onClose: {}, onText: {}, onRoom: {}, onDownloads: {},
                        onNotifications: {}, onWhatsNew: {}, onBeingFound: {})
                }
            case .markSheet:
                over(room) { MarkSheet(room: room, reading: model.openReading(in: room)!, marked: .mark(model.state.highlights[0])) {} }
            case .noteSheet:
                over(room) { MarkSheet(room: room, reading: model.openReading(in: room)!, marked: .note(model.state.notes[0])) {} }
            case .catchNote: catchUp(room) { if case .note = $0 { true } else { false } }
            case .catchMark: catchUp(room) { if case .mark = $0 { true } else { false } }
            case .catchWord: catchUp(room) { if case .word = $0 { true } else { false } }
            case .catchPrayer: catchUp(room) { if case .prayer = $0 { true } else { false } }
            case .tonightAsk, .tonightInvited: over(room) { TonightSheet(room: room) }
            case .pray: over(room) { PraySheet(room: room) }
            case .giveWord:
                over(room) {
                    GiveWordSheet(
                        room: room, reading: model.openReading(in: room),
                        word: model.state.exchanges.compactMap(\.word)[0],
                        verse: VerseAddress(bookID: "RUT", chapter: 1, verse: 8))
                }
            case .keepsake:
                NavigationStack {
                    EmberRecordScreen(reading: model.shelf(of: room)[0], onOpenVerse: { _ in }, onReadAgain: { _ in })
                }
            case .reading, .selecting, .hebrew, .hebrewWord, .openNote, .listening, .laid, .onePage, .turns, .turnsTheirs:
                RootView().onAppear { model.pendingBook = model.openReading(in: room) }
            case .welcome: OnboardingFlow(sample: .welcome) {}
            case .name: OnboardingFlow(sample: .ribbon) {}
            case .who: OnboardingFlow(sample: .who) {}
            case .them: OnboardingFlow(sample: .them) {}
            case .begin: OnboardingFlow(sample: .begin) {}
            case .send: OnboardingFlow(sample: .send) {}
            case .practice: OnboardingFlow(sample: .practice) {}
            case .roomPage: MenuScreen(entry: .rooms, onSwitch: { _ in })
            case .text: NavigationStack { TextSettingsScreen() }
            case .told: NavigationStack { NotificationSettingsScreen() }
            case .downloads: NavigationStack { DownloadsScreen() }
            case .person:
                NavigationStack {
                    PersonScreen(personID: model.members(of: room).last?.personID ?? room.id, room: room, onOpenVerse: { _, _ in })
                }
            case .invite: over(room) { InviteSheet(room: room) }
            case .newRoom: over(room) { NewRoomSheet { _ in } }
            case .inkPicker: over(room) { InkPickerSheet(room: room) }
            case .turnsSheet, .turnsGroup:
                over(room) {
                    let book = scene == .turnsSheet ? "RUT" : "PHP"
                    TurnsSheet(
                        room: room, bookID: book,
                        chapter: model.scripture.book(book, translation: .bsb)!.chapter(2)!) { _ in }
                }
            case .chapters:
                over(room) { ChaptersSheet(reading: model.openReading(in: room)!, currentChapter: 2) { _ in } }
            case .whereEveryone:
                over(room) {
                    RibbonListSheet(room: room, reading: model.openReading(in: room)!, chapter: 2, translation: .bsb) { _ in }
                }
            case .jar: NavigationStack { JarScreen(room: room) }
            case .enterInvite: NavigationStack { JoinWithInviteScreen { _ in } }
            case .whatsNew: WhatsNewScreen(release: WhatsNew.releases[0], onLeave: {})
            case .whatsNewAll: WhatsNewScreen(history: WhatsNew.releases, onLeave: {})
            case .find: NavigationStack { FindRoomScreen(onRoom: { _ in }, onPerson: { _ in }, onBeingFound: {}) }
            case .beingFound: NavigationStack { BeingFoundScreen() }
            case .question:
                NavigationStack { shell(room) }
                    .confirm(.constant(ConfirmState(
                        question: Copy.takeOffTheShelfQuestion("Jonah"),
                        choices: [ConfirmChoice(Copy.takeItOff, destructive: true) {}])), dismissTitle: Copy.keepIt)
            case .round: RoundTour(sample: .hello) {}
            case .roundRibbon: RoundTour(sample: .ribbon) {}
            case .roundHome: RoundTour(sample: .home) {}
            case .roundPlaces: RoundTour(sample: .places) {}
            case .roundEnd: RoundTour(sample: .end) {}
            }
        }
    }

    private func shell(_ room: Room) -> some View {
        Shell(
            room: room, place: $place, onOpen: { _, _ in }, onRibbon: { _, _ in }, ribbonAway: false,
            onRoom: {}, onSettings: {}, covered: false)
    }

    /// Everything left, with the one asked for first.
    private func catchUp(_ room: Room, first: (LeftForYou) -> Bool) -> some View {
        let left = model.leftForMe(in: room)
        return CatchUpScreen(room: room, left: left.filter(first) + left.filter { !first($0) }, onOpen: { _, _ in })
    }

    private func over<Content: View>(_ room: Room, @ViewBuilder _ content: @escaping () -> Content) -> some View {
        NavigationStack { shell(room) }
            .sheet(isPresented: .constant(true)) { content().environment(model) }
    }
}
#endif
