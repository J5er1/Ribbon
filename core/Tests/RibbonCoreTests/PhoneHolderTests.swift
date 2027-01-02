import XCTest
@testable import RibbonCore

// Whose things a phone holds (A83).
final class PhoneHolderTests: XCTestCase {
    let ann = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
    let ben = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

    func testSomebodyElseStartsClean() {
        XCTAssertTrue(PhoneHolder.makesWay(for: ben, held: ann))
    }

    func testTheSamePersonKeepsEverything() {
        XCTAssertFalse(PhoneHolder.makesWay(for: ann, held: ann))
    }

    func testAPersonWithNoAccountYetKeepsEverything() {
        XCTAssertNil(PhoneHolder.account(recorded: nil, signedInAs: nil, me: ann, hasSynced: false))
        XCTAssertFalse(PhoneHolder.makesWay(for: ben, held: nil))
    }

    func testAPhoneFromBeforeItWasWrittenDownCanTell() {
        XCTAssertEqual(PhoneHolder.account(recorded: nil, signedInAs: ann, me: ann, hasSynced: false), ann)
        XCTAssertEqual(PhoneHolder.account(recorded: nil, signedInAs: nil, me: ann, hasSynced: true), ann)
        XCTAssertNil(PhoneHolder.account(recorded: nil, signedInAs: nil, me: nil, hasSynced: true))
    }

    func testWhatWasWrittenDownWins() {
        XCTAssertEqual(PhoneHolder.account(recorded: ann, signedInAs: ben, me: ben, hasSynced: true), ann)
    }
}
