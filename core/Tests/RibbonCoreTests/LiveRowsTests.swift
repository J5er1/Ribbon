import XCTest
@testable import RibbonCore

// A mark or a note landing while the room is open (A76).

final class LiveRowsTests: XCTestCase {
    let mark = UUID(uuidString: "00000000-0000-4000-8000-0000000000b1")!
    let other = UUID(uuidString: "00000000-0000-4000-8000-0000000000b2")!

    // MARK: What the database said

    func testReadsTheRowTheDatabaseNames() {
        XCTAssertEqual(
            RowChange(table: "highlights", op: "INSERT", row: "00000000-0000-4000-8000-0000000000b1"),
            RowChange(table: .highlights, change: .insert, row: mark))
        XCTAssertEqual(
            RowChange(table: "notes", op: "DELETE", row: "00000000-0000-4000-8000-0000000000b1"),
            RowChange(table: .notes, change: .delete, row: mark))
    }

    func testAnythingElseIsNotAChange() {
        let row = mark.uuidString
        XCTAssertNil(RowChange(table: "cards", op: "INSERT", row: row))
        XCTAssertNil(RowChange(table: "notes", op: "TRUNCATE", row: row))
        XCTAssertNil(RowChange(table: "notes", op: "INSERT", row: "b1"))
        XCTAssertNil(RowChange(table: nil, op: "INSERT", row: row))
        XCTAssertNil(RowChange(table: "notes", op: nil, row: row))
        XCTAssertNil(RowChange(table: "notes", op: "INSERT", row: nil))
    }

    func testYourOwnMarkComingBackIsNotNews() {
        let made = RowChange(table: .highlights, change: .insert, row: mark)
        XCTAssertFalse(made.isNews(held: true, busy: false))
        XCTAssertTrue(made.isNews(held: false, busy: false))
        let takenBack = RowChange(table: .highlights, change: .delete, row: mark)
        XCTAssertFalse(takenBack.isNews(held: false, busy: false))
        XCTAssertTrue(takenBack.isNews(held: true, busy: false))
        XCTAssertTrue(RowChange(table: .notes, change: .update, row: mark).isNews(held: true, busy: false))
    }

    func testARowTakenAwayWhileItIsBeingFetchedIsNews() {
        XCTAssertTrue(RowChange(table: .highlights, change: .delete, row: mark).isNews(held: false, busy: true))
    }

    // MARK: A pull that set out earlier

    func testAPullIsToldWhatLandedAfterItSetOut() {
        var rows = LiveRows()
        rows.landed(other)
        let pull = rows.pullBegins()
        rows.landed(mark)
        XCTAssertEqual(rows.landed(since: pull), [mark])
        XCTAssertEqual(rows.landed(since: rows.pullBegins()), [])
    }

    func testAPullIsToldWhatWentAfterItSetOut() {
        var rows = LiveRows()
        rows.gone(other)
        let pull = rows.pullBegins()
        rows.gone(mark)
        XCTAssertEqual(rows.gone(since: pull), [mark])
        XCTAssertEqual(rows.gone(since: rows.pullBegins()), [])
    }

    func testTheLastWordOnARowIsTheOneThatCounts() {
        var rows = LiveRows()
        let pull = rows.pullBegins()
        rows.landed(mark)
        rows.gone(mark)
        XCTAssertEqual(rows.landed(since: pull), [])
        XCTAssertEqual(rows.gone(since: pull), [mark])
    }

    func testTwoPullsAtOnceAreEachToldTheirOwn() {
        var rows = LiveRows()
        let first = rows.pullBegins()
        rows.landed(mark)
        let second = rows.pullBegins()
        rows.landed(other)
        XCTAssertEqual(rows.landed(since: first), [mark, other])
        XCTAssertEqual(rows.landed(since: second), [other])
    }
}
