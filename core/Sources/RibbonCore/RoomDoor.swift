import Foundation

// Who a link lets in (A79). The database holds every one of these rules;
// this says the same thing, so that a screen can say it first.

/// How a room's link lets people in, chosen when the room is made.
public enum RoomDoor: String, Codable, Hashable, Sendable, CaseIterable {
    /// For one other person: the link seats whoever uses it first, and is
    /// spent. Once there are two in the room, any further link asks.
    case one
    /// A small group: the link asks, and anyone inside lets them in.
    case ask
    /// A youth group: the link asks, and only the leader sees the link, sees
    /// who is asking, and lets them in.
    case leader

    /// What a link does now, with this many people already inside.
    public func asks(members: Int) -> Bool { self != .one || members >= 2 }

    /// Whose the room is to keep: its leader, or whoever has been in it
    /// longest. They can take somebody out. Nobody, where a leader has gone.
    public static func keeper(of room: Room, members: [Membership]) -> UUID? {
        if room.door == .leader {
            return members.contains { $0.personID == room.leaderID } ? room.leaderID : nil
        }
        return members.min {
            ($0.joinedAt, $0.id.uuidString.lowercased()) < ($1.joinedAt, $1.id.uuidString.lowercased())
        }?.personID
    }

    /// Whether this person may hand out the link and answer those who ask.
    public static func mayLetIn(_ person: UUID, to room: Room, members: [Membership]) -> Bool {
        members.contains { $0.personID == person } && (room.door != .leader || room.leaderID == person)
    }

    public static func mayRemove(_ person: UUID, by me: UUID, from room: Room, members: [Membership]) -> Bool {
        person != me && members.contains { $0.personID == person } && keeper(of: room, members: members) == me
    }
}
