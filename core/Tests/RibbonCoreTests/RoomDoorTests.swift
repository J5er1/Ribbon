import XCTest
@testable import RibbonCore

// Who a link lets in (A79), as the database has it: the same cases are in
// supabase/tests/who_a_link_lets_in.sql.
final class RoomDoorTests: XCTestCase {
    let first = UUID(), second = UUID(), third = UUID()

    private func room(_ door: RoomDoor, leader: UUID? = nil) -> Room {
        Room(createdAt: Date(timeIntervalSince1970: 0), door: door, leaderID: leader)
    }

    private func members(_ people: [UUID]) -> [Membership] {
        people.enumerated().map { index, person in
            Membership(roomID: UUID(), personID: person, joinedAt: Date(timeIntervalSince1970: Double(index)))
        }.reversed()
    }

    func testALinkForOneSeatsOneAndThenAsks() {
        XCTAssertFalse(RoomDoor.one.asks(members: 1))
        XCTAssertTrue(RoomDoor.one.asks(members: 2))
        XCTAssertTrue(RoomDoor.ask.asks(members: 1))
        XCTAssertTrue(RoomDoor.leader.asks(members: 1))
    }

    func testWhoeverCameFirstKeepsTheRoom() {
        let room = room(.one), all = members([first, second])
        XCTAssertEqual(RoomDoor.keeper(of: room, members: all), first)
        XCTAssertTrue(RoomDoor.mayRemove(second, by: first, from: room, members: all))
        XCTAssertFalse(RoomDoor.mayRemove(first, by: second, from: room, members: all))
        XCTAssertFalse(RoomDoor.mayRemove(first, by: first, from: room, members: all))
        XCTAssertEqual(RoomDoor.keeper(of: room, members: members([second, third])), second)
    }

    func testAnyoneInAGroupLetsPeopleIn() {
        let room = room(.ask), all = members([first, second])
        XCTAssertTrue(RoomDoor.mayLetIn(second, to: room, members: all))
        XCTAssertFalse(RoomDoor.mayLetIn(third, to: room, members: all))
    }

    func testOnlyTheLeaderOfAYouthGroup() {
        // The leader was not the first in, and still leads.
        let room = room(.leader, leader: second), all = members([first, second, third])
        XCTAssertTrue(RoomDoor.mayLetIn(second, to: room, members: all))
        XCTAssertFalse(RoomDoor.mayLetIn(first, to: room, members: all))
        XCTAssertTrue(RoomDoor.mayRemove(first, by: second, from: room, members: all))
        XCTAssertFalse(RoomDoor.mayRemove(third, by: first, from: room, members: all))
    }

    func testNobodyLeadsByOutlasting() {
        let room = room(.leader, leader: second), left = members([first, third])
        XCTAssertNil(RoomDoor.keeper(of: room, members: left))
        XCTAssertFalse(RoomDoor.mayLetIn(first, to: room, members: left))
        XCTAssertFalse(RoomDoor.mayLetIn(second, to: room, members: left))
    }

    func testARoomSavedBeforeDoors() throws {
        let old = #"{"id":"\#(first.uuidString)","createdAt":0,"translation":"bsb"}"#
        let room = try JSONDecoder().decode(Room.self, from: Data(old.utf8))
        XCTAssertEqual(room.door, .one)
        XCTAssertNil(room.leaderID)
        XCTAssertEqual(try JSONDecoder().decode(Room.self, from: JSONEncoder().encode(self.room(.leader, leader: first))).door, .leader)
    }
}
