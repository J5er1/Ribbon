import SwiftUI
import RibbonCore

// One page between two people, on the page (§4.2, A82).
//
// Each phone says where its reading line is — the verse, and how far
// through it. The other turns that into a place on its own page, which is
// set at its own width and its own size, and goes there. RibbonCore's
// `SharedPage` decides whose move counts; this file is the part that has to
// know what a page looks like.

/// Where a line falls on a typeset chapter — the one measure both phones
/// take, so that a word said by one lands on the same word on the other.
///
/// Every height here is in the chapter's own space: 0 at its top, as
/// `ChapterLayout.verseFirstLineY` has it.
///
/// There is no test target for the app, so the cases are written down
/// here instead. A line exactly on a verse's first line is that verse at
/// part 0. Verses that begin on the same line (a paragraph of prose often
/// starts two or three) are the last of them, and the next verse is the
/// first one with a line strictly lower — never a verse on the same line,
/// which would divide by nothing. Two lines closer than a point apart are
/// part 0 rather than a division by a sliver. The last verse runs to the
/// foot of the chapter. A line above the first verse — in the running head
/// — is the first verse at part 0.
enum PagePoint {
    /// The point a line `y` down a chapter falls on. Nil for a chapter with
    /// no verses laid out.
    static func at(_ y: CGFloat, chapter: Int, in layout: ChapterLayout) -> ReadingPoint? {
        let lines = inPageOrder(layout)
        guard let first = lines.first, y.isFinite else { return nil }
        guard let here = lines.last(where: { $0.y <= y }) else {
            return ReadingPoint(chapter: chapter, verse: first.verse, part: 0)
        }
        let next = lines.first(where: { $0.y > here.y })?.y ?? layout.height
        let gap = Double(next - here.y)
        let part = gap < 1 ? 0 : Double(y - here.y) / gap
        return ReadingPoint(chapter: chapter, verse: here.verse, part: clamped(part))
    }

    /// The chapter read to its end: where a line resting on the passage end
    /// below it — or on the finishing, below the last — is.
    static func end(of chapter: Int, in layout: ChapterLayout) -> ReadingPoint? {
        inPageOrder(layout).last.map { ReadingPoint(chapter: chapter, verse: $0.verse, part: 1) }
    }

    /// How far down its chapter a point sits: the verse's first line, and
    /// the part of the way to the next line below it. A verse this version
    /// leaves out is where the one before it ends.
    static func y(of point: ReadingPoint, in layout: ChapterLayout) -> CGFloat? {
        let lines = inPageOrder(layout)
        guard let first = lines.first else { return nil }
        let top: CGFloat
        var part = CGFloat(clamped(point.part))
        if let y = layout.verseFirstLineY[point.verse] {
            top = y
        } else if let before = lines.filter({ $0.verse < point.verse }).max(by: { $0.verse < $1.verse }) {
            top = before.y
            part = 1
        } else {
            return first.y
        }
        let next = lines.first(where: { $0.y > top })?.y ?? max(layout.height, top)
        return top + part * (next - top)
    }

    /// Near enough the same place to be the same place — the measure the
    /// guess uses for a repeat.
    static func same(_ a: ReadingPoint, _ b: ReadingPoint?) -> Bool {
        guard let b else { return false }
        return a.chapter == b.chapter && a.verse == b.verse && abs(a.part - b.part) < 0.02
    }

    /// Finite and inside [0, 1]. A NaN is caught before it is clamped:
    /// clamped first, it stays a NaN.
    static func clamped(_ part: Double) -> Double {
        part.isFinite ? min(1, max(0, part)) : 0
    }

    /// Each verse and its first line, top to bottom — and, for verses that
    /// begin on the same line, in the order they are numbered.
    private static func inPageOrder(_ layout: ChapterLayout) -> [(verse: Int, y: CGFloat)] {
        layout.verseFirstLineY
            .map { (verse: $0.key, y: $0.value) }
            .sorted { $0.y == $1.y ? $0.verse < $1.verse : $0.y < $1.y }
    }
}

/// The follow's mark: a point in a chapter, as the landing has its own.
/// Placed so that putting it at the top of the screen moves the page exactly
/// as far as the step asks, which can be outside the chapter's own lines (`y` below
/// its foot, or above its head). Not a view: the page is moved by the
/// distance from it to the top of the screen, measured when the move is
/// made (I40).
struct FollowPlace: Equatable {
    var chapter: Int
    var y: CGFloat
}

/// One move the follow asks the scroll view for. Its own number, so that
/// two identical moves in a row are still two moves.
struct FollowStep: Equatable {
    enum Way: Equatable {
        /// A step, eased.
        case ease
        /// Along with their scroll, at an even speed.
        case glide
        /// A step under reduce motion: the text fades, is there, and comes
        /// back — never a cut, and never a travel (§11).
        case fade
    }
    var way: Way
    var seq: Int
}

/// What the page keeps between ticks, both as a follower and as someone
/// followed — a reference the body never reads, so writing to it redraws
/// nothing. A tick four times a second costs a tick, not a page (and not
/// the VoiceOver element under the listener's finger).
@MainActor
final class FollowLoopState {
    /// Whose move counts, and where the page has still to go (A82).
    var shared = SharedPage(me: UUID())
    /// Who was with you, when the roster was last read.
    var company: Set<UUID>?
    /// Both of you have been with each other since this began.
    var mutual = false
    /// They came to you, rather than you to them.
    var cameToMe = false
    /// Who you last stopped reading with, and when: their phone has a moment
    /// yet to hear of it, and saying they are with you is no new coming.
    var parted: (person: UUID, at: Date)?

    // The scroll, as it last reported itself.
    var phase: ScrollPhase = .idle
    var bottomInset: CGFloat = 0
    /// The bottom chrome — the Wave, the offer back, a composer — which
    /// hides what is under it.
    var chromeHeight: CGFloat = 0
    var viewportMeasured = false
    var isOpen = false
    var panelOpen = false
    /// When a note last opened or closed: its carve moves the lines for
    /// as long as `settle` takes.
    var noteMovedAt = Date.distantPast

    /// A move of ours is under way until this — set as it is asked for and
    /// again, a moment on, once it has landed, so the geometry it causes is
    /// known to be ours when it arrives.
    var movingUntil = Date.distantPast
    /// The same, when the move is the follow's: the next can take over.
    var goingUntil = Date.distantPast
    /// When a landing last asked for a move.
    var flownAt = Date.distantPast
    /// Where the page was at the last scroll that was accounted for: a
    /// finger's, or ours. A scroll nobody accounts for — VoiceOver's, a
    /// keyboard's, a trackpad's — is measured from here.
    var quietOffset: CGFloat?
    var stepSeq = 0

    // As someone followed.
    var settleDue: Date?
    var settleTask: Task<Void, Never>?
    var lastInFlight = Date.distantPast
    var lastFraction: Double = 0

    /// The loop running now, for the moves it started to report back to.
    var run: FollowRun?

    func going(for seconds: TimeInterval) {
        goingUntil = Date().addingTimeInterval(seconds)
        movingUntil = goingUntil
    }

    func isGoing(at now: Date) -> Bool {
        now < movingUntil && movingUntil == goingUntil
    }

    func nextStep(_ way: FollowStep.Way) -> FollowStep {
        stepSeq += 1
        return FollowStep(way: way, seq: stepSeq)
    }
}

/// One run of the loop: what it has heard, and where it is going.
@MainActor
final class FollowRun {
    /// How long it waits for the line their phone sends on seeing you come,
    /// before it makes do with their presence.
    static let waitForTheirLine: TimeInterval = 1.5
    /// How long before the run began a line may have arrived and still be
    /// where they are. A kept line comes every five seconds or so.
    static let freshLine: TimeInterval = 12
    /// How long the line of someone whose phone sends one may go unheard,
    /// while they are here and reading, before the follow is said again
    /// (A64): six keepalives.
    static let askAgainAfter: TimeInterval = 30

    let person: UUID
    /// When this run began listening for them: the loop's start, or their
    /// coming back into the room.
    var startedAt: Date
    /// The arrival of the last word taken.
    var fed: Date?
    /// The word the page is going to, or went to.
    var heard: HeardReading?
    /// Moves made toward it.
    var tries = 0
    /// The move under way.
    var goingTo: ReadingPoint?
    var goingToRest = true
    /// The verse a landing under VoiceOver last went to.
    var spokenTo: (chapter: Int, verse: Int)?
    /// When the follow was last said again (A64).
    var askedAt: Date?
    /// A flight on its way: since when its three seconds have run, and when
    /// it began.
    var flying: (chapter: Int, since: Date, began: Date)?
    /// A chapter a flight could not reach. Not tried again until they say
    /// something new.
    var noFlyTo: Int?

    init(person: UUID, startedAt: Date = Date()) {
        self.person = person
        self.startedAt = startedAt
    }

    /// They have left the room.
    func forget(at now: Date) {
        startedAt = now
        fed = nil
    }

    /// Whether what this phone last heard of them is news. Nothing it has
    /// already had, or older. Their presence only once there has been
    /// something: at the start their line is waited for.
    func takes(_ heard: HeardReading) -> Bool {
        if let fed, heard.report.received <= fed { return false }
        if heard.fromPresence { return fed != nil }
        return heard.report.received >= startedAt.addingTimeInterval(-Self.freshLine)
    }
}
