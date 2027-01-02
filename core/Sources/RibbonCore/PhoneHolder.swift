import Foundation

// Whose things a phone holds (A83). A phone keeps a copy of one account's
// name, groups, notes and marks. Somebody else signing in on it must never be
// handed them: what was there used to be given the new account's id and sent
// up as theirs.
public enum PhoneHolder {
    /// The account the things on this phone belong to, or nil when they have
    /// never had one. `recorded` is what the phone wrote down at a sign-in.
    /// One that signed in before it wrote that down can still tell: a person
    /// who has ever been synced carries their account's id.
    public static func account(recorded: UUID?, signedInAs: UUID?, me: UUID?, hasSynced: Bool) -> UUID? {
        recorded ?? signedInAs ?? (hasSynced ? me : nil)
    }

    /// Whether the phone is cleared before this account moves in. A person
    /// who has never had an account keeps everything, and it becomes theirs.
    public static func makesWay(for account: UUID, held: UUID?) -> Bool {
        held.map { $0 != account } ?? false
    }
}
