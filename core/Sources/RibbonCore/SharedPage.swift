import Foundation

// One page between two people (A82): either of them scrolls, and both pages
// go. There is no leader to choose. Whoever's hand moved the page last has
// it, and the other page goes where that one is.
//
// Two phones cannot both be right about "last" by their clocks, and what
// one says crosses what the other says on the way. So every move carries a
// turn: a hand on the page takes the turn after the latest it has heard of,
// the higher turn wins on both phones, and two taken at the same moment are
// settled the same way on both by whose they are. Whatever order the words
// arrive in, the two pages end in the same place.

/// Whose hand the page is in, and which taking of it that is.
public struct PageLead: Hashable, Sendable, Comparable {
    public var turn: Int
    public var by: UUID

    public init(turn: Int, by: UUID) {
        self.turn = turn
        self.by = by
    }

    public static func < (a: PageLead, b: PageLead) -> Bool {
        a.turn != b.turn ? a.turn < b.turn : a.by.uuidString < b.by.uuidString
    }
}

/// One phone's side of a shared page.
public struct SharedPage: Hashable, Sendable {
    public let me: UUID
    public private(set) var lead: PageLead
    /// Where this page has still to go, as their phone said it.
    public private(set) var target: ReadingPoint?
    /// They have come to rest there, rather than being on their way past.
    public private(set) var targetIsRest = true
    /// The last place heard, so that a place said again is not a move.
    private var last: ReadingPoint?

    /// `joining` is a page opened to go to where somebody already is: it
    /// has no say until it has been there. Any other page is its reader's.
    public init(me: UUID, joining: Bool = false) {
        self.me = me
        self.lead = PageLead(turn: joining ? 0 : 1, by: me)
    }

    public var isJoining: Bool { lead.turn == 0 }

    /// The page is where this reader's own hand put it.
    public var isMine: Bool { lead.by == me && !isJoining }

    /// This reader's hand is on the page.
    public mutating func take() {
        if !isMine { lead = PageLead(turn: lead.turn + 1, by: me) }
        target = nil
        last = nil
    }

    /// This page goes to where they are.
    public mutating func join() {
        lead = PageLead(turn: 0, by: me)
        target = nil
        last = nil
    }

    public enum Heard: Hashable, Sendable {
        /// Nothing to do: an echo, an old word, or the same place again.
        case nothing
        /// There is somewhere new to go.
        case go
        /// They have just come, and wait to be told where this page is.
        case tellThem
    }

    /// A word from the other phone. `lead` is nil from a build that does not
    /// say whose hand the page is in: then a new place it was not carried to
    /// is a move of theirs.
    public mutating func hear(
        _ at: ReadingPoint, rest: Bool, carried: Bool, lead theirs: PageLead?, from person: UUID
    ) -> Heard {
        guard let theirs else {
            if carried, !isJoining { return .nothing }
            if let last, same(last, at) {
                if rest { targetIsRest = true }
                return .nothing
            }
            lead = PageLead(turn: max(1, lead.turn), by: person)
            return go(to: at, rest: rest)
        }
        if theirs.turn < 1 {
            // Both only just come: somebody has to be somewhere.
            take()
            return .tellThem
        }
        // This page's own move, said back by the page it carried.
        if theirs.by == me, !isJoining { return .nothing }
        guard isJoining || theirs >= lead else { return .nothing }
        let taken = theirs != lead
        lead = theirs
        if !taken, let last, same(last, at) {
            if rest { targetIsRest = true }
            return .nothing
        }
        return go(to: at, rest: rest)
    }

    /// The page is there, or as near as it goes.
    public mutating func arrived() {
        target = nil
    }

    private mutating func go(to at: ReadingPoint, rest: Bool) -> Heard {
        last = at
        target = at
        targetIsRest = rest
        return .go
    }

    private func same(_ a: ReadingPoint, _ b: ReadingPoint) -> Bool {
        a.chapter == b.chapter && a.verse == b.verse && abs(a.part - b.part) < 0.005
    }
}
