import Foundation
import RibbonCore

// Local persistence: one Codable state file, written atomically. Everything
// the app knows lives here first — offline is a first-class case (§6.10),
// and the room renders from cache instantly on launch with no skeleton
// (S01). Deliberately a plain file rather than a database: the data is
// small, the shape churns less, and a person's whole shelf can be exported
// by encoding this struct (§13).

// The reader's settings, `AppSettings` and `RoomNotificationPrefs`, are
// RibbonCore's (I42): there they decode a field at a time, so a field
// added in one build cannot make the last build's file unreadable.

/// A write this phone still owes the backend (A36): the row is looked up
/// by id at replay, so nothing but the intent is stored. Persisted, because
/// a highlight made offline and forgotten at relaunch is pruned by the next
/// complete pull as if somebody had taken it back.
enum PendingWrite: Codable, Hashable {
    case quietDay(UUID)
    case highlight(UUID)
    case cardAnswer(cardID: UUID)
    case ribbon(readingID: UUID)
    /// Being found (A72): your profile's choice, keyed by your own id.
    case beingFound
    /// Your yes or no to a room being found, by your membership's id.
    case wouldOpen(membershipID: UUID)
    /// A room's line, by the room's id.
    case roomLine(roomID: UUID)
    /// Something said over the page (A77), by its id.
    case exchange(UUID)
}

/// A note this phone is still deleting: what the delete needs to know
/// after the note itself is gone from state.
struct PendingNoteDelete: Codable, Hashable {
    var readingID: UUID
    var voice: Bool
}

/// The whole of what the app remembers.
struct AppState: Codable {
    var me: Person?
    /// The account this phone's things belong to, once there has been one
    /// (A83). Somebody else signing in starts clean; they are never handed
    /// what the last person left here.
    var accountID: UUID?
    var people: [UUID: Person] = [:]
    var rooms: [Room] = []
    var memberships: [Membership] = []
    var readings: [Reading] = []
    var notes: [Note] = []
    var highlights: [Highlight] = []
    var quietDays: [QuietDay] = []
    var positions: [ReadingPosition] = []
    /// One per reading: where the room left off, offered and never applied
    /// (ledger A30).
    var ribbons: [Ribbon] = []
    var cards: [ReflectionCard] = []
    var invites: [Invite] = []
    var currentRoomID: UUID?
    var settings = AppSettings()
    var hasSeenMarginHint = false
    /// Whether the fire has ever been pulled up on this phone. The hearth
    /// says how to open the book until it has been done once (§6.1).
    var hasPulledTheFire = false
    /// Whether this device has been asked about notifications yet (§6.1).
    /// The app asks once, in context, and a question that comes back is
    /// worse than no question. Per install, never pushed: a fact about this
    /// phone, not about the person.
    var hasAskedAboutNotifications = false
    /// The what's-new release this phone last showed, or recorded as owed
    /// to nobody (A61): the id of a `WhatsNewRelease`, nil before the
    /// first launch of a build that has the screen. Per install, never
    /// pushed — it is about the build on this phone, not about the person,
    /// and a second phone with the same build has its own news to tell.
    var whatsNewSeen: String?
    /// Whether this phone has been shown round the new look (I48), or never
    /// needed to be. Per install, never pushed.
    var hasSeenNewLook = false
    /// The tag of the portrait object each face on this device came from,
    /// so a conditional fetch can be told what it already has. Persisted:
    /// a relaunch must not re-download every face in the room.
    var portraitETags: [UUID: String] = [:]
    /// The newest row this device has already accounted for, for the
    /// purpose of notifications (S19). Nil means this device has never
    /// merged anything, and the first merge sets the watermark and posts
    /// nothing at all: a first sync on a new phone restores every room a
    /// person is in, which for a couple a year into this is several hundred
    /// notes, and several hundred notifications in one breath is the single
    /// most destructive failure this feature has. It advances on every
    /// merge whether or not anything was posted.
    var notifiedThrough: Date?
    /// Invites minted on this phone that the backend has not acknowledged.
    /// Persisted, because a link the sender has already pasted into a
    /// message thread must outlive a pull that cannot see it yet (A37).
    var invitesNotYetPushed: Set<UUID> = []
    /// Invites that actually left this phone — the share sheet was opened
    /// on them. Minting is not sending: S15's pending state is about a link
    /// that was handed out, and only this device knows it pressed share.
    var invitesHandedOut: Set<UUID> = []
    /// What this phone said that the backend has not heard yet (A36,
    /// A40). Each is replayed at the top of a refresh, and the merge reads
    /// them so a pull cannot undo what is still on its way. Persisted: a
    /// take-back made offline and forgotten at relaunch would come back on
    /// the next pull with the backend copy never deleted.
    var pendingRoomPushes: Set<UUID> = []
    var pendingNoteDeletes: [UUID: PendingNoteDelete] = [:]
    var pendingNotePushes: Set<UUID> = []
    var pendingHighlightDeletes: Set<UUID> = []
    /// Embers this phone has taken off the room's shelf (I47) and the
    /// backend has not yet been seen without: kept off this phone, asked
    /// again, until a pull comes back without them.
    var pendingReadingDeletes: Set<UUID> = []
    /// Keyed, so saying the same thing twice replaces rather than repeats.
    var unsaid: [UUID: PendingWrite] = [:]
    /// Whether you can be found, and your line (A72). Kept here and pushed
    /// to your profile; your account's own row wins when it has one.
    var beingFound = BeingFound()
    /// The names of the people you have blocked, as you knew them when you
    /// did: once blocked, the server stops showing you their profile, and
    /// the list in Being found would otherwise be a list of nobody.
    var blockedNames: [UUID: String] = [:]
    /// Rooms that have closed (A73): out of the room list, their shelves
    /// still here to be kept as a file. Their readings, notes and marks stay
    /// in the lists above, as a room you have left keeps its books.
    var closedRooms: [Room] = []
    /// What your name is written in, in your room's greeting (I47).
    var nameColour = NameColour.picture

    /// What has passed between people over the page (A77).
    var exchanges: [Exchange] = []
    /// Ones taken back here that the backend still has.
    var pendingExchangeDeletes: Set<UUID> = []
    /// When you last caught up, room by room. A room with no entry starts
    /// from the day this phone first knew of it, so nothing old is news.
    var caughtUp: [UUID: Date] = [:]
    /// Readings whose ribbon you laid yourself (A77), and where: closing
    /// the book does not carry it on.
    var laidRibbons: [UUID: VerseAddress] = [:]

    /// Rooms whose door (A79) was chosen here and the backend has not heard
    /// of. Until it has, no link into them leaves this phone.
    var doorsNotYetSet: Set<UUID> = []
    /// Rooms you have asked into by a link and are not in yet.
    var waitingOn: Set<UUID> = []
    /// Rooms you have been let into and not looked at yet.
    var newlyIn: [UUID] = []
    /// The people whose arrival you have looked at, by membership.
    var arrivalsSeen: Set<UUID> = []
    /// Asks this phone has already said something about, by `Knock.id`.
    var asksTold: Set<String> = []

    enum CodingKeys: String, CodingKey {
        case accountID
        case me, people, rooms, memberships, readings, notes, highlights, quietDays, positions, ribbons, cards, invites, currentRoomID, settings, hasSeenMarginHint, hasPulledTheFire, hasAskedAboutNotifications, portraitETags, notifiedThrough, invitesNotYetPushed, invitesHandedOut
        case pendingRoomPushes, pendingNoteDeletes, pendingNotePushes, pendingHighlightDeletes, unsaid
        case pendingReadingDeletes
        case whatsNewSeen, hasSeenNewLook
        case beingFound, blockedNames, closedRooms
        case nameColour
        case exchanges, pendingExchangeDeletes, caughtUp, laidRibbons
        case doorsNotYetSet, waitingOn, newlyIn, arrivalsSeen, asksTold
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        me = try container.decodeIfPresent(Person.self, forKey: .me)
        accountID = try container.decodeIfPresent(UUID.self, forKey: .accountID)
        people = try container.decodeIfPresent([UUID: Person].self, forKey: .people) ?? [:]
        rooms = try container.decodeIfPresent([Room].self, forKey: .rooms) ?? []
        memberships = try container.decodeIfPresent([Membership].self, forKey: .memberships) ?? []
        readings = try container.decodeIfPresent([Reading].self, forKey: .readings) ?? []
        notes = try container.decodeIfPresent([Note].self, forKey: .notes) ?? []
        highlights = try container.decodeIfPresent([Highlight].self, forKey: .highlights) ?? []
        quietDays = try container.decodeIfPresent([QuietDay].self, forKey: .quietDays) ?? []
        positions = try container.decodeIfPresent([ReadingPosition].self, forKey: .positions) ?? []
        ribbons = try container.decodeIfPresent([Ribbon].self, forKey: .ribbons) ?? []
        cards = try container.decodeIfPresent([ReflectionCard].self, forKey: .cards) ?? []
        invites = try container.decodeIfPresent([Invite].self, forKey: .invites) ?? []
        currentRoomID = try container.decodeIfPresent(UUID.self, forKey: .currentRoomID)
        settings = try container.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        hasSeenMarginHint = try container.decodeIfPresent(Bool.self, forKey: .hasSeenMarginHint) ?? false
        hasPulledTheFire = try container.decodeIfPresent(Bool.self, forKey: .hasPulledTheFire) ?? false
        hasAskedAboutNotifications = try container.decodeIfPresent(Bool.self, forKey: .hasAskedAboutNotifications) ?? false
        // A file from before the screen existed has no such key, and nil is
        // exactly what it should read as: nothing told yet.
        whatsNewSeen = try container.decodeIfPresent(String.self, forKey: .whatsNewSeen)
        hasSeenNewLook = try container.decodeIfPresent(Bool.self, forKey: .hasSeenNewLook) ?? false
        portraitETags = try container.decodeIfPresent([UUID: String].self, forKey: .portraitETags) ?? [:]
        notifiedThrough = try container.decodeIfPresent(Date.self, forKey: .notifiedThrough)
        invitesNotYetPushed = try container.decodeIfPresent(Set<UUID>.self, forKey: .invitesNotYetPushed) ?? []
        invitesHandedOut = try container.decodeIfPresent(Set<UUID>.self, forKey: .invitesHandedOut) ?? []
        pendingRoomPushes = try container.decodeIfPresent(Set<UUID>.self, forKey: .pendingRoomPushes) ?? []
        pendingNoteDeletes = try container.decodeIfPresent([UUID: PendingNoteDelete].self, forKey: .pendingNoteDeletes) ?? [:]
        pendingNotePushes = try container.decodeIfPresent(Set<UUID>.self, forKey: .pendingNotePushes) ?? []
        pendingHighlightDeletes = try container.decodeIfPresent(Set<UUID>.self, forKey: .pendingHighlightDeletes) ?? []
        unsaid = try container.decodeIfPresent([UUID: PendingWrite].self, forKey: .unsaid) ?? [:]
        pendingReadingDeletes = try container.decodeIfPresent(Set<UUID>.self, forKey: .pendingReadingDeletes) ?? []
        beingFound = try container.decodeIfPresent(BeingFound.self, forKey: .beingFound) ?? BeingFound()
        blockedNames = try container.decodeIfPresent([UUID: String].self, forKey: .blockedNames) ?? [:]
        closedRooms = try container.decodeIfPresent([Room].self, forKey: .closedRooms) ?? []
        nameColour = (try? container.decodeIfPresent(NameColour.self, forKey: .nameColour)) ?? .picture
        // One a later build wrote in a way this one cannot read costs these,
        // which come back on the next pull, and never the file.
        exchanges = (try? container.decodeIfPresent([Exchange].self, forKey: .exchanges)) ?? []
        pendingExchangeDeletes = (try? container.decodeIfPresent(Set<UUID>.self, forKey: .pendingExchangeDeletes)) ?? []
        caughtUp = (try? container.decodeIfPresent([UUID: Date].self, forKey: .caughtUp)) ?? [:]
        laidRibbons = (try? container.decodeIfPresent([UUID: VerseAddress].self, forKey: .laidRibbons)) ?? [:]
        doorsNotYetSet = (try? container.decodeIfPresent(Set<UUID>.self, forKey: .doorsNotYetSet)) ?? []
        waitingOn = (try? container.decodeIfPresent(Set<UUID>.self, forKey: .waitingOn)) ?? []
        newlyIn = (try? container.decodeIfPresent([UUID].self, forKey: .newlyIn)) ?? []
        arrivalsSeen = (try? container.decodeIfPresent(Set<UUID>.self, forKey: .arrivalsSeen)) ?? []
        asksTold = (try? container.decodeIfPresent(Set<String>.self, forKey: .asksTold)) ?? []
    }
}

actor LocalStore {
    private let url: URL
    private let portraitsURL: URL
    private let audioURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Ribbon", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent("state.json")
        portraitsURL = base.appendingPathComponent("portraits", isDirectory: true)
        audioURL = base.appendingPathComponent("audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: portraitsURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: audioURL, withIntermediateDirectories: true)
    }

    func load() -> AppState {
        guard let data = try? Data(contentsOf: url) else { return AppState() }
        if let state = try? Self.decoder.decode(AppState.self, from: data) { return state }
        return salvage(data)
    }

    /// A state file this build cannot read whole (ledger A44, I17).
    ///
    /// The room's content is the backend's and comes back on the next pull;
    /// what would not come back is what only this phone knows — the
    /// reader's settings, the three "asked once" flags and the one "told
    /// once" (what's new, A61), and the invites that left this phone
    /// before the backend heard of them. Each is read on
    /// its own, so one unreadable field cannot take the rest with it, and
    /// the unreadable file is kept beside the new one rather than
    /// overwritten, so that whatever went wrong can be looked at.
    private func salvage(_ data: Data) -> AppState {
        keepTheUnreadableFile()
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return AppState()
        }
        func saved<T: Decodable>(_ key: String, _ fallback: T) -> T {
            guard let raw = object[key],
                  let bytes = try? JSONSerialization.data(withJSONObject: raw, options: [.fragmentsAllowed]),
                  let value = try? Self.decoder.decode(T.self, from: bytes)
            else { return fallback }
            return value
        }
        var state = AppState()
        state.settings = saved("settings", AppSettings())
        state.hasSeenMarginHint = saved("hasSeenMarginHint", false)
        state.hasPulledTheFire = saved("hasPulledTheFire", false)
        state.hasAskedAboutNotifications = saved("hasAskedAboutNotifications", false)
        state.hasSeenNewLook = saved("hasSeenNewLook", false)
        state.whatsNewSeen = saved("whatsNewSeen", String?.none)
        state.invitesNotYetPushed = saved("invitesNotYetPushed", Set<UUID>())
        state.invitesHandedOut = saved("invitesHandedOut", Set<UUID>())
        // Deliberately not salvaged: `notifiedThrough`. Nil means this device
        // has never merged, which makes the next merge silent (S19) — and
        // after a reset that is exactly right, because everything is about
        // to arrive at once.
        return state
    }

    /// One copy, replaced each time, at `state.json.unreadable`.
    private func keepTheUnreadableFile() {
        let kept = url.deletingLastPathComponent().appendingPathComponent("state.json.unreadable")
        try? FileManager.default.removeItem(at: kept)
        try? FileManager.default.copyItem(at: url, to: kept)
    }

    func save(_ state: AppState) {
        guard let data = try? Self.encoder.encode(state) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: Files

    func portraitFileURL(_ name: String) -> URL {
        portraitsURL.appendingPathComponent(name)
    }

    func audioFileURL(_ name: String) -> URL {
        audioURL.appendingPathComponent(name)
    }

    func writePortrait(_ data: Data, personID: UUID) throws -> String {
        let name = "\(personID.uuidString).jpg"
        try data.write(to: portraitsURL.appendingPathComponent(name), options: .atomic)
        return name
    }

    /// Free space on the device, for the one honest count in the product
    /// (S05 — megabytes measure a phone, not a person).
    nonisolated static func freeMegabytes() -> Int? {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        guard
            let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
            let capacity = values.volumeAvailableCapacityForImportantUsage
        else { return nil }
        return Int(capacity / 1_000_000)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
