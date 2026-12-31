import Foundation

// The object model, straight from build book §03. Three relationships carry
// the whole product:
//   1. Ink lives on membership — a person has a color in a room, not a color.
//   2. Position is per-person, per-reading — there is no shared "where we are."
//   3. Notes belong to the reading, not the person — they were left for you.

// TranslationID and the translation registry live in Translations.swift.

/// An account. Portrait is close to required — presence is faces. Skipping
/// gives a monogram in their ink.
public struct Person: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// File name of the portrait image in local storage, or a storage path
    /// remotely. Nil renders a monogram in the person's ink.
    public var portraitPath: String?
    public var translation: TranslationID

    public init(id: UUID = UUID(), name: String, portraitPath: String? = nil, translation: TranslationID = .bsb) {
        self.id = id
        self.name = name
        self.portraitPath = portraitPath
        self.translation = translation
    }

    enum CodingKeys: String, CodingKey { case id, name, portraitPath, translation }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        portraitPath = try c.decodeIfPresent(String.self, forKey: .portraitPath)
        // A person saved without a version reads the default, as on Android.
        translation = try c.decodeIfPresent(TranslationID.self, forKey: .translation) ?? .bsb
    }

    /// The monogram shown when there is no portrait.
    public var monogram: String {
        String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()
    }
}

/// 2–12 people (§2.3, raised from six by A70). The app's root. A person
/// may hold several rooms; they never interact — nothing crosses between
/// them (§2.4).
public struct Room: Codable, Hashable, Identifiable, Sendable {
    /// Twelve, and there are twelve inks, so everyone in a full room has
    /// one of their own (A70).
    public static let capacity = 12

    public var id: UUID
    /// Optional. When empty, the interface derives a name from members'
    /// first names.
    public var name: String?
    public var createdAt: Date
    /// Subscription lapsed → the room is paused: presence off, new notes
    /// off. Reading and everything already left stays, forever (§2.5).
    public var isPaused: Bool
    /// The version this room read while a room had one (ledger A42,
    /// reversed by A60). A mark now follows its original words into every
    /// version, so the page shows the person's own version
    /// (`TranslationChoice.page`) and nothing reads this for display. It is
    /// still decoded and written because shipped clients read and write it.
    public var translation: TranslationID
    /// One line about the room for people who find it (A72). Nil until
    /// somebody in it writes one.
    public var line: String?
    /// When the room closed (§6.8, A73): everyone agreed, or it had been
    /// quiet for thirty days and one person asked. Nil while it is open. A
    /// closed room keeps everything, and its shelf can be kept as a file.
    public var closedAt: Date?
    /// How its link lets people in, and who leads it if anyone does (A79).
    public var door: RoomDoor
    public var leaderID: UUID?

    public init(id: UUID = UUID(), name: String? = nil, createdAt: Date, isPaused: Bool = false, translation: TranslationID = .bsb, line: String? = nil, closedAt: Date? = nil, door: RoomDoor = .one, leaderID: UUID? = nil) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.isPaused = isPaused
        self.translation = translation
        self.line = line
        self.closedAt = closedAt
        self.door = door
        self.leaderID = leaderID
    }

    enum CodingKeys: String, CodingKey { case id, name, createdAt, isPaused, translation, line, closedAt, door, leaderID }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        isPaused = try c.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
        // A room saved before rooms had a version reads the default.
        translation = try c.decodeIfPresent(TranslationID.self, forKey: .translation) ?? .bsb
        line = try c.decodeIfPresent(String.self, forKey: .line)
        closedAt = try c.decodeIfPresent(Date.self, forKey: .closedAt)
        door = (try? c.decodeIfPresent(RoomDoor.self, forKey: .door)) ?? .one
        leaderID = try c.decodeIfPresent(UUID.self, forKey: .leaderID)
    }
}

/// Person × Room. Ink lives here, not on Person — you're teal in one room
/// and ochre in another.
public struct Membership: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var roomID: UUID
    public var personID: UUID
    /// Nil while the room is two people (both draw from the whole palette
    /// freely, per highlight) or while an ink pick is still waiting (§4.5).
    public var ink: Ink?
    public var joinedAt: Date
    /// Whether this person has said yes to the room being found (A72). The
    /// room is found only while everyone has (`RoomOpenness`).
    public var wouldOpen: Bool
    /// Whether this person has asked for the room to close (§6.8, A73). It
    /// closes once everyone has (`RoomClosing`).
    public var wouldClose: Bool

    public init(id: UUID = UUID(), roomID: UUID, personID: UUID, ink: Ink? = nil, joinedAt: Date, wouldOpen: Bool = false, wouldClose: Bool = false) {
        self.id = id
        self.roomID = roomID
        self.personID = personID
        self.ink = ink
        self.joinedAt = joinedAt
        self.wouldOpen = wouldOpen
        self.wouldClose = wouldClose
    }

    enum CodingKeys: String, CodingKey { case id, roomID, personID, ink, joinedAt, wouldOpen, wouldClose }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        roomID = try c.decode(UUID.self, forKey: .roomID)
        personID = try c.decode(UUID.self, forKey: .personID)
        ink = try c.decodeIfPresent(Ink.self, forKey: .ink)
        joinedAt = try c.decode(Date.self, forKey: .joinedAt)
        // A membership saved before rooms could be found has said nothing.
        wouldOpen = try c.decodeIfPresent(Bool.self, forKey: .wouldOpen) ?? false
        wouldClose = try c.decodeIfPresent(Bool.self, forKey: .wouldClose) ?? false
    }
}

/// A book, in a room. The active unit. A room has one open reading at a time.
public struct Reading: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var roomID: UUID
    public var bookID: String
    public var startedAt: Date
    /// Set when the book is finished; a finished reading is an ember.
    public var finishedAt: Date?
    /// The campfire. `handiwork` is the general mechanic (§2.8) — the code
    /// says handiwork everywhere and fire only in the campfire's own module.
    public var handiwork: Handiwork
    /// The version this book was read in, as A42 pinned it. Since A60 the
    /// page shows each person's own version, open book or finished, and
    /// nothing reads this for display; it is kept because shipped clients
    /// read and write it.
    public var translation: TranslationID

    public init(id: UUID = UUID(), roomID: UUID, bookID: String, startedAt: Date, finishedAt: Date? = nil, handiwork: Handiwork, translation: TranslationID = .bsb) {
        self.id = id
        self.roomID = roomID
        self.bookID = bookID
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.handiwork = handiwork
        self.translation = translation
    }

    enum CodingKeys: String, CodingKey { case id, roomID, bookID, startedAt, finishedAt, handiwork, translation }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        roomID = try c.decode(UUID.self, forKey: .roomID)
        bookID = try c.decode(String.self, forKey: .bookID)
        startedAt = try c.decode(Date.self, forKey: .startedAt)
        finishedAt = try c.decodeIfPresent(Date.self, forKey: .finishedAt)
        handiwork = try c.decode(Handiwork.self, forKey: .handiwork)
        translation = try c.decodeIfPresent(TranslationID.self, forKey: .translation) ?? .bsb
    }

    public var isFinished: Bool { finishedAt != nil }
}

/// What kind a note is: a voice memo or a written thought.
public enum NoteKind: String, Codable, Hashable, Sendable {
    case voice
    case written
}

/// How a fresh voice note's transcript is doing (S04). Transcripts are not
/// optional: they are how the deaf read this app, and how anyone finds a
/// note again six months later (§11).
public enum TranscriptState: String, Codable, Hashable, Sendable {
    case pending    // "Transcript coming"
    case ready
    case failed     // "No transcript for this one." + Try again
}

/// A voice memo or written thought pinned to a verse. Always "left," never
/// posted, shared, or sent — being found later is the emotional beat.
public struct Note: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var readingID: UUID
    public var authorID: UUID
    public var verse: VerseAddress
    public var kind: NoteKind
    /// Written body, for written notes.
    public var body: String?
    /// Local file name / remote storage path of the audio, for voice notes.
    public var audioPath: String?
    /// Normalized waveform peaks (0...1) drawn in the author's ink. The
    /// waveform is the visual; no duration is ever displayed — a duration
    /// is a count and it makes people self-conscious about how long they
    /// talked (S04).
    public var waveform: [Float]?
    public var transcript: String?
    public var transcriptState: TranscriptState?
    public var createdAt: Date
    /// Who has found this note. The record stays; the author is never told
    /// (no read receipts — §6.3).
    public var foundBy: Set<UUID>
    /// Composed offline and not yet landed: the mark renders as a hairline
    /// outline in the author's ink until it lands (§4.4). No spinner, no
    /// toast, no retry button.
    public var isPending: Bool

    public init(
        id: UUID = UUID(), readingID: UUID, authorID: UUID, verse: VerseAddress,
        kind: NoteKind, body: String? = nil, audioPath: String? = nil,
        waveform: [Float]? = nil, transcript: String? = nil,
        transcriptState: TranscriptState? = nil, createdAt: Date,
        foundBy: Set<UUID> = [], isPending: Bool = false
    ) {
        self.id = id
        self.readingID = readingID
        self.authorID = authorID
        self.verse = verse
        self.kind = kind
        self.body = body
        self.audioPath = audioPath
        self.waveform = waveform
        self.transcript = transcript
        self.transcriptState = transcriptState
        self.createdAt = createdAt
        self.foundBy = foundBy
        self.isPending = isPending
    }
}

/// Verse range + ink. Ink semantics change at three people (§4.5). Existing
/// highlights are never recolored. A highlight is a mark on a shared page,
/// not a possession — when someone leaves, their highlights stay (§6.8).
public struct Highlight: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var readingID: UUID
    public var authorID: UUID
    public var range: VerseRange
    public var ink: Ink
    public var createdAt: Date

    public init(id: UUID = UUID(), readingID: UUID, authorID: UUID, range: VerseRange, ink: Ink, createdAt: Date) {
        self.id = id
        self.readingID = readingID
        self.authorID = authorID
        self.range = range
        self.ink = ink
        self.createdAt = createdAt
    }
}

/// A reflection card's life (§4.6). Sealed cards never name who hasn't
/// answered, never show how many have, never expire, never nag. Any member
/// may set a sealed card down for the room; it leaves without ceremony.
public enum CardState: String, Codable, Hashable, Sendable {
    case sealed
    case open
    case setDown
}

/// A reflection. Opens only when every member has answered.
/// (Cards ship in phase two — the model exists now because the object model
/// and the schema should not churn when they arrive.)
public struct ReflectionCard: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var readingID: UUID
    public var chapter: Int
    public var question: String
    /// One answer per member. Answers are visible only to their author
    /// until the card opens.
    public var answers: [UUID: String]
    public var state: CardState
    public var openedAt: Date?
    /// Asked by someone in the room (A75), not written by Ribbon.
    public var byTheRoom: Bool
    /// Who asked it, when the room did.
    public var writtenBy: UUID?

    public init(
        id: UUID = UUID(), readingID: UUID, chapter: Int, question: String, answers: [UUID: String] = [:],
        state: CardState = .sealed, openedAt: Date? = nil, byTheRoom: Bool = false, writtenBy: UUID? = nil
    ) {
        self.id = id
        self.readingID = readingID
        self.chapter = chapter
        self.question = question
        self.answers = answers
        self.state = state
        self.openedAt = openedAt
        self.byTheRoom = byTheRoom
        self.writtenBy = writtenBy
    }

    enum CodingKeys: String, CodingKey {
        case id, readingID, chapter, question, answers, state, openedAt, byTheRoom, writtenBy
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        readingID = try container.decode(UUID.self, forKey: .readingID)
        chapter = try container.decode(Int.self, forKey: .chapter)
        question = try container.decode(String.self, forKey: .question)
        state = try container.decode(CardState.self, forKey: .state)
        openedAt = try container.decodeIfPresent(Date.self, forKey: .openedAt)
        byTheRoom = try container.decodeIfPresent(Bool.self, forKey: .byTheRoom) ?? false
        writtenBy = try container.decodeIfPresent(UUID.self, forKey: .writtenBy)

        if let stringDict = try? container.decode([String: String].self, forKey: .answers) {
            var map: [UUID: String] = [:]
            for (k, v) in stringDict {
                if let uuid = UUID(uuidString: k) {
                    map[uuid] = v
                }
            }
            answers = map
        } else if let array = try? container.decode([String].self, forKey: .answers) {
            var map: [UUID: String] = [:]
            var i = 0
            while i + 1 < array.count {
                if let uuid = UUID(uuidString: array[i]) {
                    map[uuid] = array[i + 1]
                }
                i += 2
            }
            answers = map
        } else {
            answers = [:]
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(readingID, forKey: .readingID)
        try container.encode(chapter, forKey: .chapter)
        try container.encode(question, forKey: .question)
        try container.encode(state, forKey: .state)
        try container.encodeIfPresent(openedAt, forKey: .openedAt)
        try container.encode(byTheRoom, forKey: .byTheRoom)
        try container.encodeIfPresent(writtenBy, forKey: .writtenBy)

        var stringDict: [String: String] = [:]
        for (k, v) in answers {
            stringDict[k.uuidString.lowercased()] = v
        }
        try container.encode(stringDict, forKey: .answers)
    }
}

/// A marked day — the grace mechanic (§4.7). Declared by a person, never
/// inferred by the app. Marked in the marker's local day. No limit, no
/// ledger: a counted grace is not grace.
public struct QuietDay: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var roomID: UUID
    public var personID: UUID
    /// The marker's local calendar day, "yyyy-MM-dd".
    public var localDate: String
    /// The marker's time zone identifier at the moment of marking, so the
    /// banked interval is the marker's day everywhere (§4.9 — there is no
    /// midnight, anywhere, for anyone).
    public var timeZoneID: String
    public var markedAt: Date

    public init(id: UUID = UUID(), roomID: UUID, personID: UUID, localDate: String, timeZoneID: String, markedAt: Date) {
        self.id = id
        self.roomID = roomID
        self.personID = personID
        self.localDate = localDate
        self.timeZoneID = timeZoneID
        self.markedAt = markedAt
    }

    public init(id: UUID = UUID(), roomID: UUID, personID: UUID, markedAt: Date, timeZone: TimeZone, calendar: Calendar = Calendar(identifier: .gregorian)) {
        var cal = calendar
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: markedAt)
        let date = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        self.init(id: id, roomID: roomID, personID: personID, localDate: date, timeZoneID: timeZone.identifier, markedAt: markedAt)
    }

    /// The interval during which this quiet day banks the fire: the marker's
    /// local day, midnight to midnight in their zone.
    public var bankedInterval: DateInterval? {
        guard let zone = TimeZone(identifier: timeZoneID) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let parts = localDate.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]; comps.month = parts[1]; comps.day = parts[2]
        guard let start = cal.date(from: comps),
              let end = cal.date(byAdding: .day, value: 1, to: start) else { return nil }
        return DateInterval(start: start, end: end)
    }
}

/// An invitation into a room. The link is the whole mechanism (S15): no
/// contact-list permission, no email field, no invite-by-username.
public struct Invite: Codable, Hashable, Identifiable, Sendable {
    public static let lifetimeDays = 30

    public var id: UUID
    public var roomID: UUID
    public var createdBy: UUID
    public var createdAt: Date
    public var expiresAt: Date

    public init(id: UUID = UUID(), roomID: UUID, createdBy: UUID, createdAt: Date) {
        self.id = id
        self.roomID = roomID
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.expiresAt = createdAt.addingTimeInterval(TimeInterval(Invite.lifetimeDays) * 24 * 3600)
    }

    /// An invite as the backend holds it. The expiry is the column's, not
    /// this device's arithmetic: a row minted on another phone, or by an
    /// older build with a different lifetime, still expires when the
    /// database says it does. (Kotlin's `Invite` has taken `expiresAt` as a
    /// defaulted parameter all along, for the same reason.)
    public init(id: UUID, roomID: UUID, createdBy: UUID, createdAt: Date, expiresAt: Date) {
        self.id = id
        self.roomID = roomID
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.expiresAt = expiresAt
    }

    /// The link is the whole mechanism (S15). The domain is the one the
    /// room owns: readribbon.app (the brief's ribbon.bible was not
    /// acquired).
    public func url() -> URL {
        URL(string: "https://readribbon.app/i/\(id.uuidString.lowercased())")!
    }
}

/// Where a person is in a reading. Never shared as "where we are" — two
/// people in Mark are simply in two places in Mark, and that is not a
/// problem to be solved.
public struct ReadingPosition: Codable, Hashable, Sendable {
    public var readingID: UUID
    public var personID: UUID
    public var chapter: Int
    public var verse: Int
    public var updatedAt: Date

    public init(readingID: UUID, personID: UUID, chapter: Int, verse: Int, updatedAt: Date) {
        self.readingID = readingID
        self.personID = personID
        self.chapter = chapter
        self.verse = verse
        self.updatedAt = updatedAt
    }
}

/// The ribbon: where the room left off, held out — never a leaderboard
/// (ledger A30).
///
/// One per reading. It is placed by whoever last closed the book having
/// moved, and it is *offered, never applied*: moving the ribbon moves nobody.
/// It appears as one quiet line on the room screen and a mark in the chapter
/// list, both of which are places you have to look. A per-person ribbon would
/// be a leaderboard with the numbers taken out, so there is one object and
/// nothing to compare; the app never says anyone is behind, because it never
/// puts the ribbon and a reader's own place in a sentence together.
///
/// `personID` is who left it, which the room does see — "Ruth left the
/// ribbon at Mark 4" is an act of care performed in public, the same shape as
/// banking the fire (§4.7).
public struct Ribbon: Codable, Hashable, Sendable {
    public var readingID: UUID
    public var personID: UUID
    public var chapter: Int
    public var verse: Int
    public var placedAt: Date

    public init(readingID: UUID, personID: UUID, chapter: Int, verse: Int, placedAt: Date) {
        self.readingID = readingID
        self.personID = personID
        self.chapter = chapter
        self.verse = verse
        self.placedAt = placedAt
    }
}
