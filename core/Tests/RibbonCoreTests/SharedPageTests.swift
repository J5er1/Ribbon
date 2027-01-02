import XCTest
@testable import RibbonCore

// One page between two people (A82): whose move counts, on both phones.
final class SharedPageTests: XCTestCase {
    let ann = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
    let ben = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

    func at(_ verse: Int, _ part: Double = 0, chapter: Int = 2) -> ReadingPoint {
        ReadingPoint(chapter: chapter, verse: verse, part: part)
    }

    /// What `from`'s phone says of its page, heard by `to`.
    @discardableResult
    func say(_ from: SharedPage, _ place: ReadingPoint, rest: Bool = true, to: inout SharedPage) -> SharedPage.Heard {
        to.hear(place, rest: rest, carried: !from.isMine, lead: from.lead, from: from.me)
    }

    func testJoiningGoesToWhereTheyAre() {
        var a = SharedPage(me: ann), b = SharedPage(me: ben, joining: true)
        // Ben's page says where it opened. Ann's does not go there.
        XCTAssertEqual(say(b, at(1), to: &a), .tellThem)
        XCTAssertNil(a.target)
        XCTAssertEqual(say(a, at(9), to: &b), .go)
        XCTAssertEqual(b.target, at(9))
        b.arrived()
        // And saying so moves nobody.
        XCTAssertEqual(say(b, at(9), to: &a), .nothing)
    }

    func testEitherOfThemMovesBoth() {
        var a = SharedPage(me: ann), b = SharedPage(me: ben, joining: true)
        say(a, at(9), to: &b)
        b.take()
        XCTAssertTrue(b.isMine)
        XCTAssertEqual(say(b, at(12), rest: false, to: &a), .go)
        XCTAssertEqual(a.target, at(12))
        XCTAssertFalse(a.targetIsRest)
        XCTAssertFalse(a.isMine)
        a.take()
        XCTAssertNil(a.target)
        XCTAssertEqual(say(a, at(4), to: &b), .go)
        XCTAssertEqual(b.target, at(4))
    }

    func testAPlaceSaidAgainMovesNobody() {
        var a = SharedPage(me: ann), b = SharedPage(me: ben, joining: true)
        say(a, at(9, 0.4), rest: false, to: &b)
        XCTAssertEqual(say(a, at(9, 0.4), to: &b), .nothing)
        XCTAssertTrue(b.targetIsRest)
        b.arrived()
        XCTAssertEqual(say(a, at(9, 0.4), to: &b), .nothing)
        XCTAssertNil(b.target)
        XCTAssertEqual(say(a, at(9, 0.5), to: &b), .go)
    }

    func testAnOlderWordArrivingLateIsNotWhereTheyAre() {
        let a = SharedPage(me: ann)
        var b = SharedPage(me: ben, joining: true)
        say(a, at(9), to: &b)
        b.take()
        // Said before Ann heard that Ben had it.
        XCTAssertEqual(say(a, at(10), to: &b), .nothing)
        XCTAssertTrue(b.isMine)
    }

    func testTwoHandsAtOnceEndInOnePlace() {
        var a = SharedPage(me: ann), b = SharedPage(me: ben, joining: true)
        say(a, at(9), to: &b)
        b.take()
        say(b, at(10), to: &a)
        // Ann takes it from Ben as Ben, who has it, goes on scrolling.
        a.take()
        let fromB = b
        XCTAssertEqual(say(a, at(3), to: &b), .go)
        XCTAssertEqual(say(fromB, at(14), to: &a), .nothing)
        XCTAssertEqual(b.target, at(3))
        XCTAssertNil(a.target)
    }

    func testTwoTurnsTakenTogetherAreSettledTheSameWayOnBoth() {
        var a = SharedPage(me: ann), b = SharedPage(me: ben)
        XCTAssertEqual(a.lead.turn, b.lead.turn)
        let fromA = a, fromB = b
        XCTAssertEqual(say(fromA, at(3), to: &b), .nothing)
        XCTAssertEqual(say(fromB, at(7), to: &a), .go)
        XCTAssertEqual(a.lead, b.lead)
        XCTAssertNil(b.target)
    }

    func testBothOnlyJustCome() {
        var a = SharedPage(me: ann, joining: true), b = SharedPage(me: ben, joining: true)
        let fromA = a, fromB = b
        XCTAssertEqual(say(fromB, at(7), to: &a), .tellThem)
        XCTAssertEqual(say(fromA, at(3), to: &b), .tellThem)
        XCTAssertEqual(say(b, at(7), to: &a), .go)
        XCTAssertEqual(say(a, at(3), to: &b), .nothing)
        XCTAssertEqual(a.target, at(7))
    }

    // Ann closes the book and comes back to Ben, whose page her own last
    // move had carried.
    func testComingBackGoesToThem() {
        var a = SharedPage(me: ann), b = SharedPage(me: ben, joining: true)
        say(a, at(9), to: &b)
        b.arrived()
        a = SharedPage(me: ann, joining: true)
        XCTAssertEqual(say(a, at(1), to: &b), .tellThem)
        XCTAssertNil(b.target)
        XCTAssertEqual(say(b, at(9), to: &a), .go)
        XCTAssertEqual(a.target, at(9))
    }

    func testABuildThatDoesNotSayWhoseHand() {
        var b = SharedPage(me: ben, joining: true)
        XCTAssertEqual(b.hear(at(9), rest: true, carried: false, lead: nil, from: ann), .go)
        b.arrived()
        XCTAssertEqual(b.hear(at(9), rest: true, carried: false, lead: nil, from: ann), .nothing)
        XCTAssertEqual(b.hear(at(11), rest: true, carried: true, lead: nil, from: ann), .nothing)
        b.take()
        XCTAssertEqual(b.hear(at(12), rest: true, carried: false, lead: nil, from: ann), .go)
    }
}
