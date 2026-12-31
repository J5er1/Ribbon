import Foundation

// What passes between people over the page (A77): "me too" on somebody's
// mark, a reply under a note, a word given, something to pray for, tonight.
// One kind of row for all of it, because each is the same thing: one person,
// saying something, about something, once. Only its own author ever adds or
// removes one, so a change of mind is another row, never an edit of
// somebody else's.

public enum ExchangeKind: String, Codable, Hashable, Sendable, CaseIterable {
    /// About a mark or a note: it struck you too.
    case meToo = "me_too"
    /// About a mark or a note: to be talked about, face to face.
    case talkLater = "talk_later"
    /// It has been talked about.
    case talked
    /// About a mark or a note: something said back.
    case reply
    /// One of the Bible's own words, kept, or given to somebody.
    case word
    /// Something to pray for.
    case prayer
    /// About a prayer: you have prayed for it.
    case prayed
    /// Shall we read tonight, and when.
    case tonight
    /// About an evening: yes, or not tonight.
    case yes
    case notTonight = "not_tonight"
}

/// A word of the Hebrew, Aramaic or Greek, as it stands in its verse, with
/// enough of what the dictionary says to be read without opening it.
public struct GivenWord: Codable, Hashable, Sendable {
    /// As it is spelled in the verse.
    public var text: String
    /// How to say it.
    public var translit: String
    /// What the giver's version says for it; nil when it says nothing for
    /// it on its own.
    public var rendering: String?
    /// The dictionary's meaning.
    public var meaning: String?
    /// Strong's number, by which the same word is known elsewhere.
    public var strongs: String?
    public var isHebrew: Bool

    public init(
        text: String, translit: String, rendering: String? = nil,
        meaning: String? = nil, strongs: String? = nil, isHebrew: Bool
    ) {
        self.text = text
        self.translit = translit
        self.rendering = rendering
        self.meaning = meaning
        self.strongs = strongs
        self.isHebrew = isHebrew
    }
}

public struct Exchange: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var roomID: UUID
    /// The book it was said over; nil for a prayer or an evening.
    public var readingID: UUID?
    public var kind: ExchangeKind
    /// The mark, note, prayer or evening it is about.
    public var about: UUID?
    public var personID: UUID
    /// Who a word was given to; nil is everybody, or nobody in particular.
    public var toID: UUID?
    public var verse: VerseAddress?
    public var body: String?
    public var word: GivenWord?
    /// When the evening is.
    public var at: Date?
    public var createdAt: Date

    public init(
        id: UUID = UUID(), roomID: UUID, readingID: UUID? = nil, kind: ExchangeKind,
        about: UUID? = nil, personID: UUID, toID: UUID? = nil, verse: VerseAddress? = nil,
        body: String? = nil, word: GivenWord? = nil, at: Date? = nil, createdAt: Date
    ) {
        self.id = id
        self.roomID = roomID
        self.readingID = readingID
        self.kind = kind
        self.about = about
        self.personID = personID
        self.toID = toID
        self.verse = verse
        self.body = body
        self.word = word
        self.at = at
        self.createdAt = createdAt
    }
}

/// How an evening stands, from one person's side of it.
public enum Evening: Equatable, Sendable {
    /// Nobody has asked.
    case open
    /// You asked, and nobody has said yes yet. Nothing says who has not.
    case asked(Exchange)
    /// Somebody asked, and you have not said.
    case invited(Exchange)
    /// It is on: who, besides whoever asked, said yes.
    case agreed(Exchange, with: [UUID])
    /// You said not tonight.
    case declined(Exchange)
}

public enum Exchanges {
    /// The longest thing a reply, a prayer or a word's line may say.
    public static let longest = 500

    /// Said about one thing, oldest first.
    public static func replies(to id: UUID, in all: [Exchange]) -> [Exchange] {
        all.filter { $0.kind == .reply && $0.about == id }.sorted(by: earlier)
    }

    /// Who said "me too" about it, each once, in the order they did.
    public static func meToo(about id: UUID, in all: [Exchange]) -> [UUID] {
        distinct(all.filter { $0.kind == .meToo && $0.about == id }.sorted(by: earlier).map(\.personID))
    }

    /// Your own "me too", to be taken back by a second tap.
    public static func mine(_ kind: ExchangeKind, about id: UUID, by person: UUID, in all: [Exchange]) -> Exchange? {
        all.first { $0.kind == kind && $0.about == id && $0.personID == person }
    }

    /// Whether it is waiting to be talked about: asked for since it was last
    /// talked about.
    public static func isToTalkAbout(_ id: UUID, in all: [Exchange]) -> Bool {
        guard let asked = latest(.talkLater, about: id, in: all) else { return false }
        guard let talked = latest(.talked, about: id, in: all) else { return true }
        return earlier(talked, asked)
    }

    /// Everything waiting to be talked about, the latest asked for first.
    public static func toTalkAbout(in all: [Exchange]) -> [UUID] {
        let asked = all.filter { $0.kind == .talkLater }.sorted { earlier($1, $0) }
        return distinct(asked.compactMap(\.about)).filter { isToTalkAbout($0, in: all) }
    }

    /// Prayers, latest first.
    public static func prayers(in all: [Exchange]) -> [Exchange] {
        all.filter { $0.kind == .prayer }.sorted { earlier($1, $0) }
    }

    /// Whoever has prayed for it, each once.
    public static func prayed(for id: UUID, in all: [Exchange]) -> [UUID] {
        distinct(all.filter { $0.kind == .prayed && $0.about == id }.sorted(by: earlier).map(\.personID))
    }

    /// Words kept and given, latest first, the same word from the same verse
    /// once: whoever gave it stands before whoever only kept it.
    public static func words(in all: [Exchange]) -> [Exchange] {
        var kept: [Exchange] = []
        for one in all.filter({ $0.kind == .word && $0.word != nil }).sorted(by: { earlier($1, $0) }) {
            if let i = kept.firstIndex(where: { $0.word?.text == one.word?.text && $0.verse == one.verse }) {
                if kept[i].body == nil, kept[i].toID == nil, one.body != nil || one.toID != nil { kept[i] = one }
            } else {
                kept.append(one)
            }
        }
        return kept
    }

    // MARK: Tonight

    /// How long after the hour an evening is still that evening.
    public static let eveningLasts: TimeInterval = 3 * 60 * 60

    /// The hour asked for: that time today, or tomorrow's when today's has
    /// already gone.
    public static func hour(_ minutes: Int, from now: Date, in calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: now)
        func at(_ day: Date) -> Date {
            calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) ?? now
        }
        let today = at(day)
        if today > now { return today }
        return calendar.date(byAdding: .day, value: 1, to: day).map(at) ?? today
    }

    /// The evening that still stands, if one does: the latest asked for.
    public static func evening(in all: [Exchange], for me: UUID, now: Date) -> Evening {
        let standing = all.filter { one in
            guard one.kind == .tonight, let at = one.at else { return false }
            return at.addingTimeInterval(eveningLasts) > now && one.createdAt <= now.addingTimeInterval(300)
        }
        guard let ask = standing.max(by: earlier) else { return .open }
        let answers = all.filter { ($0.kind == .yes || $0.kind == .notTonight) && $0.about == ask.id }
        // The last thing each person said is what they said.
        var said: [UUID: Exchange] = [:]
        for answer in answers.sorted(by: earlier) { said[answer.personID] = answer }
        let coming = answers.sorted(by: earlier).map(\.personID)
        let yes = distinct(coming).filter { said[$0]?.kind == .yes && $0 != ask.personID }
        if ask.personID == me {
            return yes.isEmpty ? .asked(ask) : .agreed(ask, with: yes)
        }
        switch said[me]?.kind {
        case .yes: return .agreed(ask, with: yes)
        case .notTonight: return .declined(ask)
        default: return .invited(ask)
        }
    }

    // MARK: -

    static func earlier(_ a: Exchange, _ b: Exchange) -> Bool {
        a.createdAt == b.createdAt ? a.id.uuidString < b.id.uuidString : a.createdAt < b.createdAt
    }

    private static func latest(_ kind: ExchangeKind, about id: UUID, in all: [Exchange]) -> Exchange? {
        all.filter { $0.kind == kind && $0.about == id }.max(by: earlier)
    }

    private static func distinct(_ ids: [UUID]) -> [UUID] {
        var seen: Set<UUID> = []
        return ids.filter { seen.insert($0).inserted }
    }
}

/// One thing somebody left while you were away.
public enum LeftForYou: Identifiable, Hashable, Sendable {
    /// A note, and the mark its writer made on the same verse, if any.
    case note(Note, mark: Highlight?)
    case mark(Highlight)
    /// Said back to something of yours, or under something you spoke under.
    case reply(Exchange)
    case word(Exchange)
    case prayer(Exchange)

    public var id: UUID {
        switch self {
        case .note(let note, _): note.id
        case .mark(let mark): mark.id
        case .reply(let one), .word(let one), .prayer(let one): one.id
        }
    }

    public var personID: UUID {
        switch self {
        case .note(let note, _): note.authorID
        case .mark(let mark): mark.authorID
        case .reply(let one), .word(let one), .prayer(let one): one.personID
        }
    }

    public var at: Date {
        switch self {
        case .note(let note, _): note.createdAt
        case .mark(let mark): mark.createdAt
        case .reply(let one), .word(let one), .prayer(let one): one.createdAt
        }
    }
}

/// What to catch up on (A77): everything the others left since you last
/// caught up, one at a time, in the order it was left.
public enum CatchUp {
    /// `since` is when you last caught up. A note goes by whether you have
    /// found it, not by when: one nobody has opened is still waiting,
    /// however long ago it was left.
    public static func left(
        for me: UUID, notes: [Note], marks: [Highlight], exchanges: [Exchange], since: Date
    ) -> [LeftForYou] {
        var used: Set<UUID> = []
        var left: [LeftForYou] = []
        for note in notes where note.authorID != me && !note.foundBy.contains(me) {
            let mark = marks.first {
                $0.authorID == note.authorID && $0.readingID == note.readingID
                    && $0.range.chapter == note.verse.chapter && $0.range.verses.contains(note.verse.verse)
            }
            if let mark { used.insert(mark.id) }
            left.append(.note(note, mark: mark))
        }
        for mark in marks
        where mark.authorID != me && mark.createdAt > since && !used.contains(mark.id) {
            left.append(.mark(mark))
        }
        let yours = Set(notes.filter { $0.authorID == me }.map(\.id))
            .union(marks.filter { $0.authorID == me }.map(\.id))
            .union(exchanges.filter { $0.personID == me }.map { $0.kind == .reply ? $0.about ?? $0.id : $0.id })
        for one in exchanges where one.personID != me && one.createdAt > since {
            switch one.kind {
            case .reply:
                if let about = one.about, yours.contains(about) { left.append(.reply(one)) }
            case .word:
                // Kept for themselves is theirs; given, to you or to
                // everybody, is left for you.
                if one.toID == me || (one.toID == nil && one.body != nil) { left.append(.word(one)) }
            case .prayer:
                left.append(.prayer(one))
            case .meToo, .talkLater, .talked, .prayed, .tonight, .yes, .notTonight:
                break
            }
        }
        return left.sorted { $0.at == $1.at ? $0.id.uuidString < $1.id.uuidString : $0.at < $1.at }
    }
}
