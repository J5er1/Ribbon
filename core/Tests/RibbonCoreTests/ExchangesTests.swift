import XCTest
@testable import RibbonCore

// What passes between people over the page (A77).
final class ExchangesTests: XCTestCase {
    let room = UUID(), reading = UUID()
    let me = UUID(), maya = UUID(), theo = UUID()
    let noon = Date(timeIntervalSince1970: 1_798_632_000)

    private func say(
        _ kind: ExchangeKind, by person: UUID, about: UUID? = nil, to: UUID? = nil,
        after seconds: TimeInterval = 0, body: String? = nil, word: GivenWord? = nil, at: Date? = nil,
        verse: Int? = nil
    ) -> Exchange {
        Exchange(
            roomID: room, readingID: reading, kind: kind, about: about, personID: person, toID: to,
            verse: verse.map { VerseAddress(bookID: "RUT", chapter: 2, verse: $0) },
            body: body, word: word, at: at, createdAt: noon.addingTimeInterval(seconds))
    }

    private func note(by person: UUID, verse: Int, after seconds: TimeInterval = 0, foundBy: Set<UUID> = []) -> Note {
        Note(
            readingID: reading, authorID: person, verse: VerseAddress(bookID: "RUT", chapter: 2, verse: verse),
            kind: .written, body: "x", createdAt: noon.addingTimeInterval(seconds), foundBy: foundBy)
    }

    private func mark(by person: UUID, verse: Int, after seconds: TimeInterval = 0) -> Highlight {
        Highlight(
            readingID: reading, authorID: person,
            range: VerseRange(bookID: "RUT", chapter: 2, startVerse: verse, endVerse: verse),
            ink: .rose, createdAt: noon.addingTimeInterval(seconds))
    }

    func testRepliesReadInTheOrderTheyWereSaid() {
        let on = UUID()
        let all = [
            say(.reply, by: maya, about: on, after: 20, body: "b"),
            say(.reply, by: me, about: on, after: 10, body: "a"),
            say(.reply, by: me, about: UUID(), body: "elsewhere"),
        ]
        XCTAssertEqual(Exchanges.replies(to: on, in: all).map(\.body), ["a", "b"])
    }

    func testMeTooSaysEachPersonOnce() {
        let on = UUID()
        let all = [say(.meToo, by: maya, about: on, after: 5), say(.meToo, by: theo, about: on), say(.meToo, by: maya, about: on)]
        XCTAssertEqual(Set(Exchanges.meToo(about: on, in: all)), [maya, theo])
        XCTAssertEqual(Exchanges.meToo(about: on, in: all).count, 2)
        XCTAssertNotNil(Exchanges.mine(.meToo, about: on, by: maya, in: all))
        XCTAssertNil(Exchanges.mine(.meToo, about: on, by: me, in: all))
    }

    func testTalkedAboutIsDoneUntilAskedForAgain() {
        let on = UUID(), other = UUID()
        var all = [say(.talkLater, by: me, about: on), say(.talkLater, by: maya, about: other, after: 1)]
        XCTAssertEqual(Exchanges.toTalkAbout(in: all), [other, on])
        all.append(say(.talked, by: maya, about: on, after: 10))
        XCTAssertEqual(Exchanges.toTalkAbout(in: all), [other])
        all.append(say(.talkLater, by: maya, about: on, after: 20))
        XCTAssertEqual(Exchanges.toTalkAbout(in: all), [on, other])
    }

    func testAWordKeptTwiceIsThereOnceAndTheGiftStands() {
        let wing = GivenWord(text: "כְּנָפָיו", translit: "kənāpāw", isHebrew: true)
        let gift = say(.word, by: maya, to: me, body: "for you", word: wing, verse: 12)
        let kept = say(.word, by: me, after: 30, word: wing, verse: 12)
        let elsewhere = say(.word, by: me, after: 40, word: wing, verse: 13)
        XCTAssertEqual(Exchanges.words(in: [gift, kept, elsewhere]).map(\.id), [elsewhere.id, gift.id])
    }

    // MARK: Tonight

    func testTheHourIsTodaysUntilItHasGone() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let day = utc.startOfDay(for: noon)
        let eight = day.addingTimeInterval(20 * 3600)
        XCTAssertEqual(Exchanges.hour(20 * 60, from: day.addingTimeInterval(12 * 3600), in: utc), eight)
        XCTAssertEqual(
            Exchanges.hour(20 * 60, from: day.addingTimeInterval(21 * 3600), in: utc),
            eight.addingTimeInterval(24 * 3600))
    }

    func testAnEveningFromBothSides() {
        let at = noon.addingTimeInterval(8 * 3600)
        let ask = say(.tonight, by: me, at: at)
        XCTAssertEqual(Exchanges.evening(in: [], for: me, now: noon), .open)
        XCTAssertEqual(Exchanges.evening(in: [ask], for: me, now: noon), .asked(ask))
        XCTAssertEqual(Exchanges.evening(in: [ask], for: maya, now: noon), .invited(ask))
        let no = say(.notTonight, by: maya, about: ask.id, after: 10)
        XCTAssertEqual(Exchanges.evening(in: [ask, no], for: maya, now: noon), .declined(ask))
        // Nobody is told of a no: it is still only asked.
        XCTAssertEqual(Exchanges.evening(in: [ask, no], for: me, now: noon), .asked(ask))
        let yes = say(.yes, by: maya, about: ask.id, after: 20)
        XCTAssertEqual(Exchanges.evening(in: [ask, no, yes], for: me, now: noon), .agreed(ask, with: [maya]))
        XCTAssertEqual(Exchanges.evening(in: [ask, no, yes], for: maya, now: noon), .agreed(ask, with: [maya]))
        XCTAssertEqual(Exchanges.evening(in: [ask, no, yes], for: theo, now: noon), .invited(ask))
    }

    func testAnEveningPasses() {
        let at = noon.addingTimeInterval(8 * 3600)
        let ask = say(.tonight, by: me, at: at)
        XCTAssertEqual(Exchanges.evening(in: [ask], for: me, now: at.addingTimeInterval(3600)), .asked(ask))
        XCTAssertEqual(Exchanges.evening(in: [ask], for: me, now: at.addingTimeInterval(4 * 3600)), .open)
        // The latest asked for is the one that stands.
        let later = say(.tonight, by: maya, after: 60, at: at.addingTimeInterval(1800))
        XCTAssertEqual(Exchanges.evening(in: [ask, later], for: me, now: noon), .invited(later))
    }

    // MARK: Catch up

    func testWhatWasLeftForYou() {
        let old = mark(by: maya, verse: 1, after: -100)
        let new = mark(by: maya, verse: 3, after: 30)
        let mine = mark(by: me, verse: 4, after: 1)
        let under = mark(by: maya, verse: 10, after: 9)
        let waiting = note(by: maya, verse: 10, after: 10)
        let found = note(by: maya, verse: 11, foundBy: [me])
        let toMine = say(.reply, by: maya, about: mine.id, after: 40, body: "yes")
        let toNobody = say(.reply, by: maya, about: UUID(), after: 41, body: "other")
        let left = CatchUp.left(
            for: me, notes: [waiting, found], marks: [old, new, mine, under],
            exchanges: [toMine, toNobody, say(.meToo, by: maya, about: mine.id, after: 42)], since: noon)
        XCTAssertEqual(left, [.note(waiting, mark: under), .mark(new), .reply(toMine)])
    }

    func testANoteWaitsHoweverOldItIs() {
        let waiting = note(by: maya, verse: 10, after: -9_000)
        XCTAssertEqual(
            CatchUp.left(for: me, notes: [waiting], marks: [], exchanges: [], since: noon).map(\.id), [waiting.id])
    }

    func testAWordKeptIsTheirsAndAWordGivenIsYours() {
        let word = GivenWord(text: "חֶסֶד", translit: "ḥesed", isHebrew: true)
        let kept = say(.word, by: maya, after: 1, word: word, verse: 20)
        let given = say(.word, by: maya, to: me, after: 2, word: word, verse: 20)
        let toTheo = say(.word, by: maya, to: theo, after: 3, body: "hi", word: word, verse: 20)
        let prayer = say(.prayer, by: theo, after: 4, body: "my mother")
        XCTAssertEqual(
            CatchUp.left(for: me, notes: [], marks: [], exchanges: [kept, given, toTheo, prayer], since: noon),
            [.word(given), .prayer(prayer)])
    }

    func testARowFromALaterBuildReads() throws {
        // What a phone writes, it reads back whole.
        let one = say(.word, by: me, to: maya, body: "x", word: GivenWord(text: "λόγος", translit: "logos", isHebrew: false), verse: 1)
        XCTAssertEqual(try JSONDecoder().decode(Exchange.self, from: JSONEncoder().encode(one)), one)
        XCTAssertEqual(ExchangeKind.allCases.map(\.rawValue), [
            "me_too", "talk_later", "talked", "reply", "word", "prayer", "prayed", "tonight", "yes", "not_tonight",
        ])
    }
}
