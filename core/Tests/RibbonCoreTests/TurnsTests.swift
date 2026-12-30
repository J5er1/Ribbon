import XCTest
@testable import RibbonCore

final class TurnsTests: XCTestCase {
    private let daniel = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let maya = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    private let theo = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!

    /// Paragraphs, each a list of its verses' lengths.
    private func chapter(_ paragraphs: [[Int]], n: Int = 1) -> ScriptureChapter {
        var verse = 0
        return ScriptureChapter(n: n, blocks: paragraphs.map { lengths in
            ScriptureBlock(s: .p, x: lengths.map { length in
                verse += 1
                return ScriptureSpan(v: verse, t: String(repeating: "a", count: length))
            })
        })
    }

    private func spans(_ turns: [Turn]) -> [[Int]] { turns.map { [$0.first, $0.last] } }

    /// However it is cut, every verse is read once, in order.
    private func assertWhole(_ turns: [Turn], _ chapter: ScriptureChapter, line: UInt = #line) {
        XCTAssertEqual(turns.flatMap { Array($0.verses) }, chapter.verseNumbers, line: line)
    }

    func testEverySplitCoversTheChapterOnce() {
        let long = chapter([[90, 120, 200], [80, 300], [150], [400, 90, 60, 70], [20]])
        for split in TurnSplit.allCases {
            for readers in 1...6 {
                assertWhole(Turns.cut(long, by: split, readers: readers), long)
            }
        }
    }

    func testAVerseEachGoesRound() {
        let turns = Turns.cut(chapter([[50, 50, 50, 50]]), by: .verse, readers: 3, from: 1)
        XCTAssertEqual(spans(turns), [[1, 1], [2, 2], [3, 3], [4, 4]])
        XCTAssertEqual(turns.map(\.reader), [1, 2, 0, 1])
    }

    func testAChapterEachIsOneTurn() {
        let turns = Turns.cut(chapter([[50, 50], [50]]), by: .chapter, readers: 2, from: 1)
        XCTAssertEqual(turns, [Turn(first: 1, last: 3, reader: 1)])
    }

    /// Even by the words, not by the count of the verses.
    func testPartsAreEvenByLength() {
        let turns = Turns.cut(chapter([[600, 100, 100, 100, 100, 100, 100]]), by: .part, readers: 2)
        XCTAssertEqual(spans(turns), [[1, 1], [2, 7]])
    }

    func testPartsPreferAParagraph() {
        // Halfway is verse 5; the paragraph beginning at 6 is close enough.
        let turns = Turns.cut(chapter([[100, 100, 100, 100, 100], [100, 100, 100]]), by: .part, readers: 2)
        XCTAssertEqual(spans(turns), [[1, 5], [6, 8]])
    }

    func testMoreReadersThanVerses() {
        let turns = Turns.cut(chapter([[80, 80]]), by: .part, readers: 5)
        XCTAssertEqual(spans(turns), [[1, 1], [2, 2]])
    }

    /// Short paragraphs are read together, and a line left over goes with
    /// what came before it.
    func testPassagesGatherShortParagraphs() {
        let turns = Turns.cut(
            chapter([[200, 100], [100], [200, 200], [380], [50]]), by: .passage, readers: 2)
        XCTAssertEqual(spans(turns), [[1, 3], [4, 5], [6, 7]])
        XCTAssertEqual(turns.map(\.reader), [0, 1, 0])
    }

    func testALongPassageStillChangesOver() {
        let turns = Turns.cut(chapter([Array(repeating: 250, count: 10)]), by: .passage, readers: 2)
        XCTAssertEqual(spans(turns), [[1, 4], [5, 8], [9, 10]])
    }

    /// A short psalm is one passage. It is halved rather than read by one.
    func testTooFewPassagesAreSharedOut() {
        let turns = Turns.cut(chapter([[90, 90, 90, 90, 90, 90]]), by: .passage, readers: 2)
        XCTAssertEqual(spans(turns), [[1, 3], [4, 6]])
    }

    func testStanzasArePassages() {
        func line(_ s: BlockStyle, _ v: Int) -> ScriptureBlock {
            ScriptureBlock(s: s, x: [ScriptureSpan(v: v, t: String(repeating: "a", count: 200))])
        }
        let psalm = ScriptureChapter(n: 1, blocks: [
            line(.q1, 1), line(.q1, 2), ScriptureBlock(s: .b, x: []), line(.q1, 3), line(.q2, 4),
        ])
        XCTAssertEqual(spans(Turns.cut(psalm, by: .passage, readers: 2)), [[1, 2], [3, 4]])
    }

    func testAnEmptyChapterHasNoTurns() {
        XCTAssertEqual(Turns.cut(ScriptureChapter(n: 1, blocks: []), by: .part, readers: 2), [])
        XCTAssertNil(ReadingTurns(of: ScriptureChapter(n: 1, blocks: []), in: "RUT", by: .part, people: [daniel, maya]))
        XCTAssertNil(ReadingTurns(of: chapter([[90]]), in: "RUT", by: .part, people: [daniel]))
    }

    func testPassingToTheEndAndOn() throws {
        var reading = try XCTUnwrap(ReadingTurns(
            of: chapter([[90, 90, 90]]), in: "RUT", by: .verse, people: [daniel, maya]))
        XCTAssertEqual(reading.reader, daniel)
        XCTAssertEqual(reading.nextReader, maya)
        reading.pass()
        XCTAssertEqual(reading.reader, maya)
        reading.pass()
        XCTAssertTrue(reading.isLast)
        XCTAssertEqual(reading.reader, daniel)
        // Daniel closed the chapter, so Maya opens the next.
        XCTAssertEqual(reading.nextReader, maya)
        reading.pass()
        XCTAssertNil(reading.turn)
        XCTAssertEqual(reading.step, 3)
        reading.pass()
        XCTAssertEqual(reading.step, 3)
        reading.goOn(to: chapter([[90, 90]], n: 2))
        XCTAssertEqual(reading.chapter, 2)
        XCTAssertEqual(reading.reader, maya)
        XCTAssertEqual(reading.step, 4)
    }

    func testAChapterEachPassesTheNextChapter() throws {
        var reading = try XCTUnwrap(ReadingTurns(
            of: chapter([[90]]), in: "RUT", by: .chapter, people: [daniel, maya, theo], from: 2))
        XCTAssertEqual(reading.reader, theo)
        reading.goOn(to: chapter([[90]], n: 2))
        XCTAssertEqual(reading.reader, daniel)
    }

    func testWhatArrivesIsChecked() throws {
        let sound = try XCTUnwrap(ReadingTurns(
            of: chapter([[90, 90]]), in: "RUT", by: .verse, people: [daniel, maya]))
        XCTAssertTrue(sound.isSound)
        let sent = try JSONDecoder().decode(ReadingTurns.self, from: JSONEncoder().encode(sound))
        XCTAssertEqual(sent, sound)
        var broken = sound
        broken.turns[0].reader = 2
        XCTAssertFalse(broken.isSound)
        broken = sound
        broken.now = 3
        XCTAssertFalse(broken.isSound)
        broken = sound
        broken.turns[0].last = 0
        XCTAssertFalse(broken.isSound)
        broken = sound
        broken.people = [daniel, daniel]
        XCTAssertFalse(broken.isSound)
    }

    func testTheLatestWins() throws {
        let made = chapter([[90, 90]])
        let one = try XCTUnwrap(ReadingTurns(id: daniel, of: made, in: "RUT", by: .verse, people: [daniel, maya]))
        var later = one
        later.pass()
        XCTAssertTrue(one.yields(to: later))
        XCTAssertFalse(later.yields(to: one))
        XCTAssertFalse(one.yields(to: one))
        // Both pressed start: both phones keep the same one.
        let other = try XCTUnwrap(ReadingTurns(id: maya, of: made, in: "RUT", by: .verse, people: [maya, daniel]))
        XCTAssertTrue(other.yields(to: one))
        XCTAssertFalse(one.yields(to: other))
    }
}
