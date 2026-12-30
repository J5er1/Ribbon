import Foundation

// A mark or a note that lands while the room is open (A76). The database
// says which row changed on the room's channel; the phone asks for that row
// and nothing else. What is here is the part with no network in it: reading
// what the database said, and keeping a pull that set out earlier from
// undoing what has landed since.

/// One row the database says has changed. It names the row and never says
/// what is in it: the phone fetches that itself, under the room's own rules.
public struct RowChange: Hashable, Sendable {
    public enum Table: String, Sendable {
        case highlights, notes
    }

    public enum Change: String, Sendable {
        case insert = "INSERT"
        case update = "UPDATE"
        case delete = "DELETE"
    }

    public let table: Table
    public let change: Change
    public let row: UUID

    public init(table: Table, change: Change, row: UUID) {
        self.table = table
        self.change = change
        self.row = row
    }

    /// From the broadcast's own words, `{"table", "op", "row"}`. Nil for
    /// anything else: a table this build does not know is a newer server's
    /// business, and the ordinary pull still brings it.
    public init?(table: String?, op: String?, row: String?) {
        guard let table = table.flatMap(Table.init(rawValue:)),
              let change = op.flatMap(Change.init(rawValue:)),
              let row = row.flatMap(UUID.init(uuidString:))
        else { return nil }
        self.init(table: table, change: change, row: row)
    }

    /// Whether there is anything to ask for. Your own mark comes back to the
    /// phone that made it, and a row already held, or already gone, is not
    /// news. `busy` is a fetch under way, whose answer may be about to put
    /// back a row that has just been taken away.
    public func isNews(held: Bool, busy: Bool) -> Bool {
        switch change {
        case .insert: !held
        case .update: true
        case .delete: held || busy
        }
    }
}

/// What has landed, or been taken away, since each pull set out.
///
/// A pull takes seconds and answers with the room as it was when each table
/// was read. A mark that lands in between is missing from that answer, which
/// calls itself complete, so the merge would take the mark off the page
/// again; one taken back in between would be put back. A pull is told what
/// it cannot know.
public struct LiveRows: Sendable {
    private var clock = 0
    private var landedAt: [UUID: Int] = [:]
    private var goneAt: [UUID: Int] = [:]

    public init() {}

    /// A pull is setting out. What it returns is handed back with its answer.
    public mutating func pullBegins() -> Int {
        clock += 1
        return clock
    }

    public mutating func landed(_ row: UUID) {
        clock += 1
        landedAt[row] = clock
        goneAt[row] = nil
    }

    public mutating func gone(_ row: UUID) {
        clock += 1
        goneAt[row] = clock
        landedAt[row] = nil
    }

    /// The rows an answer may be missing without their having gone.
    public func landed(since pull: Int) -> Set<UUID> {
        Set(landedAt.filter { $0.value > pull }.keys)
    }

    /// The rows an answer may still have though they are gone.
    public func gone(since pull: Int) -> Set<UUID> {
        Set(goneAt.filter { $0.value > pull }.keys)
    }
}
