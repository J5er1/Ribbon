import Foundation

// Taking turns reading aloud (A80). The owner: "we actually read chapers and
// split them so the turn thing should have multiple ways to". Here is where
// a chapter is cut, whose piece is whose, and how two phones agree on it.

/// How a chapter is shared out.
public enum TurnSplit: String, Codable, CaseIterable, Hashable, Sendable {
    /// The chapter, one part for each reader.
    case part
    /// A few verses at a time, changing over where the text itself pauses.
    case passage
    /// A verse each.
    case verse
    /// A chapter each.
    case chapter
}

/// One person's piece: the verses, and whose it is, counted in the readers'
/// own order.
public struct Turn: Codable, Hashable, Sendable {
    public var first: Int
    public var last: Int
    public var reader: Int

    public init(first: Int, last: Int, reader: Int) {
        self.first = first
        self.last = last
        self.reader = reader
    }

    public var verses: ClosedRange<Int> { first...max(first, last) }
}

public enum Turns {
    /// A passage is at least this long, in characters: two or three verses,
    /// about half a minute aloud.
    static let leastPassage = 360
    /// And changes over by here, paragraph or not.
    static let mostPassage = 1_000

    /// A chapter shared out. Pieces are in reading order, cover every verse
    /// once, and the readers go round from `starter`.
    public static func cut(
        _ chapter: ScriptureChapter, by split: TurnSplit, readers: Int, from starter: Int = 0
    ) -> [Turn] {
        let readers = max(1, readers)
        let text = Measured(chapter)
        guard let first = text.verses.first, let last = text.verses.last else { return [] }
        let pieces: [(Int, Int)] = switch split {
        case .chapter: [(first, last)]
        case .verse: text.verses.map { ($0, $0) }
        case .part: parts(text, readers)
        case .passage: passages(text, readers)
        }
        return pieces.enumerated().map { index, piece in
            Turn(first: piece.0, last: piece.1, reader: (starter + index) % readers)
        }
    }

    /// Even by the length of the words rather than the count of the verses,
    /// each cut moved to a paragraph's start when one is near enough.
    private static func parts(_ text: Measured, _ readers: Int) -> [(Int, Int)] {
        let count = min(readers, text.verses.count)
        guard count > 1 else { return [(text.verses[0], text.verses[text.verses.count - 1])] }
        // How much has been read before each verse.
        var before: [Int] = []
        var total = 0
        for verse in text.verses {
            before.append(total)
            total += text.length[verse] ?? 0
        }
        let near = total / count / 4
        var cuts = [0]
        for part in 1..<count {
            let target = total * part / count
            // Every part after this one still needs a verse of its own.
            let allowed = (cuts[cuts.count - 1] + 1)...(text.verses.count - (count - part))
            func nearest(_ places: [Int]) -> Int? {
                places.min { abs(before[$0] - target) < abs(before[$1] - target) }
            }
            let paragraph = nearest(allowed.filter { text.starts.contains(text.verses[$0]) })
            if let paragraph, abs(before[paragraph] - target) <= near {
                cuts.append(paragraph)
            } else {
                cuts.append(nearest(Array(allowed)) ?? allowed.lowerBound)
            }
        }
        return cuts.indices.map { index in
            let end = index + 1 < cuts.count ? cuts[index + 1] - 1 : text.verses.count - 1
            return (text.verses[cuts[index]], text.verses[end])
        }
    }

    /// Paragraphs and stanzas, the short ones read together. A chapter with
    /// too few to go round is shared out evenly instead.
    private static func passages(_ text: Measured, _ readers: Int) -> [(Int, Int)] {
        var pieces: [(Int, Int)] = []
        var start: Int?
        var end = 0
        var length = 0
        for verse in text.verses {
            if let from = start,
               length >= mostPassage || (length >= leastPassage && text.starts.contains(verse)) {
                pieces.append((from, end))
                start = nil
                length = 0
            }
            if start == nil { start = verse }
            end = verse
            length += text.length[verse] ?? 0
        }
        if let from = start {
            // A line or two left over goes with what came before it.
            if length < leastPassage / 2, let previous = pieces.popLast() {
                pieces.append((previous.0, end))
            } else {
                pieces.append((from, end))
            }
        }
        return pieces.count < readers ? parts(text, readers) : pieces
    }

    /// A chapter as the cutting sees it: its verses in order, how long each
    /// is, and which of them begin a paragraph or a stanza.
    private struct Measured {
        var verses: [Int] = []
        var length: [Int: Int] = [:]
        var starts: Set<Int> = []

        init(_ chapter: ScriptureChapter) {
            for verse in chapter.verseNumbers where verse > (verses.last ?? 0) { verses.append(verse) }
            for (verse, text) in chapter.ownTexts() { length[verse] = text.utf16.count }
            var fresh = true
            for block in chapter.blocks {
                if block.s == .b || block.s == .d {
                    fresh = true
                    continue
                }
                if fresh || block.s == .p, let verse = block.x.first?.v { starts.insert(verse) }
                fresh = false
            }
        }
    }
}

/// A chapter being read aloud in turns, as every phone in it holds it. It
/// carries its own cuts, so two people in two versions, whose paragraphs
/// fall differently, still change over at the same verse.
public struct ReadingTurns: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    /// Goes up by one each time anything changes. The highest is the truth.
    public var step: Int
    public var split: TurnSplit
    /// In the order they read.
    public var people: [UUID]
    public var bookID: String
    public var chapter: Int
    public var turns: [Turn]
    /// Which turn it is; one past the last when the chapter has been read.
    public var now: Int

    /// Nil when there is nothing to share out, or nobody to share it with.
    public init?(
        id: UUID = UUID(), of chapter: ScriptureChapter, in bookID: String,
        by split: TurnSplit, people: [UUID], from starter: Int = 0
    ) {
        let turns = Turns.cut(chapter, by: split, readers: people.count, from: starter)
        guard people.count > 1, !turns.isEmpty else { return nil }
        self.id = id
        self.step = 0
        self.split = split
        self.people = people
        self.bookID = bookID
        self.chapter = chapter.n
        self.turns = turns
        self.now = 0
    }

    /// The turn being read, or nil when the chapter is done.
    public var turn: Turn? { turns.indices.contains(now) ? turns[now] : nil }
    public var reader: UUID? { turn.map { people[$0.reader] } }
    public var isLast: Bool { now == turns.count - 1 }

    /// Whose turn comes next. After a chapter's last turn it is whoever is
    /// next in line, so nobody always opens.
    public var nextReader: UUID {
        if turns.indices.contains(now + 1) { return people[turns[now + 1].reader] }
        return people[((turns.last?.reader ?? 0) + 1) % people.count]
    }

    /// This turn is over.
    public mutating func pass() {
        guard now < turns.count else { return }
        now += 1
        step += 1
    }

    /// On to another chapter, shared out the same way.
    public mutating func goOn(to next: ScriptureChapter) {
        let starter = people.firstIndex(of: nextReader) ?? 0
        let cut = Turns.cut(next, by: split, readers: people.count, from: starter)
        guard !cut.isEmpty else { return }
        turns = cut
        chapter = next.n
        now = 0
        step += 1
    }

    /// What arrived from another phone hangs together. Anything that does
    /// not is dropped whole.
    public var isSound: Bool {
        (2...50).contains(people.count) && Set(people).count == people.count
            && chapter > 0 && step >= 0 && (1...200).contains(turns.count) && (0...turns.count).contains(now)
            && turns.allSatisfy { people.indices.contains($0.reader) && $0.first > 0 && $0.last >= $0.first }
    }

    /// Two people can press start at once. Both phones keep the same one.
    public func yields(to other: ReadingTurns) -> Bool {
        id == other.id ? other.step > step : other.id.uuidString < id.uuidString
    }
}
