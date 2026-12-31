import SwiftUI
import RibbonCore

// S02 — the surface everything else exists to protect. No top bar, no back
// button, no toolbar until you ask for one. Two ways out, both at the
// bottom: the Wave mark, and a downward drag from scroll-top that settles
// like a book closing.

/// Where the book is asked to open: a verse, or the card at the foot of a
/// chapter. A card is not a verse — it sits below the chapter's last one
/// (§4.6) — and "The cards are open" has to land on the card, not on the
/// chapter a whole chapter above it.
enum ReadingPlace: Equatable {
    case verse(VerseAddress)
    case card(chapter: Int)
}

struct ReadingScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Bold Text, which adds weight to the page on Literata's own axis
    /// (A68). Read here, where the page's theme is built, so that turning
    /// it on or off sets the page again.
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    let room: Room
    let reading: Reading
    /// A named place to open at (a waiting row's note, a quoted verse, a
    /// card that has opened) — nil opens at your own position.
    var openAt: ReadingPlace?
    /// The page has been let up: the book is open, not still rising under
    /// a pull that may yet be let go.
    var isOpen = true
    var onClose: () -> Void
    var onFinished: () -> Void
    /// "Start another" at the finishing (§6.5) — lands in the chooser
    /// (S13), not back on the room's way-in.
    var onStartAnother: () -> Void
    /// The page held up from the Wave and following the finger home (I46):
    /// how far it is up, in points.
    var onLift: (CGFloat) -> Void = { _ in }
    /// Let go short of home: the page goes back down, from the speed it
    /// was going up at.
    var onLiftCancelled: (CGFloat) -> Void = { _ in }
    /// Let go past home, or flung: closed, and the page goes on up and
    /// away at that speed, the room under it.
    var onCloseUp: (CGFloat) -> Void = { _ in }
    /// The room's ribbon on its way up from the foot (I47), drawn by the
    /// root: the page's own is drawn once it has landed.
    var ribbonArriving = false
    /// The page's ribbon pulled down (I47): how far, in points. The page
    /// follows it.
    var onDrop: (CGFloat) -> Void = { _ in }
    /// The same pull, across: how far the finger has strayed sideways, and
    /// where on the screen it took hold. The page hangs from it.
    var onDropSway: (CGFloat, CGPoint) -> Void = { _, _ in }
    /// Let go short of home: the page goes back up, from the speed it was
    /// coming down at.
    var onDropCancelled: (CGFloat) -> Void = { _ in }
    /// Let go past home, or flung: closed, and the page goes on down at
    /// that speed, the room over it.
    var onCloseDown: (CGFloat) -> Void = { _ in }

    // Composition state
    /// What the page has selected (A62). A reference the body never reads:
    /// a handle crossing a word redraws the toolbar over it, and nothing
    /// else — not the page, not every chapter's marks.
    @State private var selection = PageSelection()
    /// The page column's width (A69).
    @State private var columnWidth: CGFloat = 0
    /// The verse a note is being written or spoken on, drawn held while the
    /// composer has the focus and the page's selection has let go (S05).
    @State private var heldVerse: VerseAddress?
    @State private var composer: ComposerState?
    /// A verse's own words, on a page of their own over this one.
    @State private var original: OriginalShown?
    @State private var recorder = VoiceRecorder()
    @State private var editingNote: Note?
    /// A mark you made just now, revealed along its words (A41d).
    @State private var justMarked: UUID?
    /// The typeset page of each chapter on screen, and the way to its
    /// selection (A62).
    @State private var pages: [Int: ChapterPageHandle] = [:]
    /// The chapter list (A31), from the running-head pill at the foot.
    @State private var showChapters = false
    /// What is behind the ribbon (I47), from its tail.
    @State private var showRibbonList = false
    /// The one question about notifications (§6.1), raised from the two
    /// moments the build book names — a note left, and a note found.
    @State private var askAboutNotifications = false
    /// Your own place when the book opened, so closing knows whether you
    /// read anywhere (A30). Not where the page was sent: opening on a note
    /// and closing again is a glance, and a glance leaves no ribbon.
    @State private var openedAt: VerseAddress?
    /// Where you are right now, as the page reports it — ahead of the
    /// throttled save, so the ribbon is left where you were and not where
    /// the last save was.
    @State private var latestAddress: VerseAddress?
    /// The chapter the running head names. Kept apart from
    /// `latestAddress`, and written only when it changes, so that the page
    /// is not re-read on every verse a scroll passes.
    @State private var headChapter: Int?
    /// Licensed chapters that would not come, and how many times each has
    /// been asked for — the retry re-keys the fetch (A45).
    @State private var chapterAttempts: [Int: Int] = [:]
    @State private var chapterFailed: Set<Int> = []

    // Open note (one at a time; a stack opens whole)
    @State private var openNoteVerse: VerseAddress?
    @State private var noteCardHeight: CGFloat = 120
    @State private var noteSlotY: [Int: CGFloat] = [:]

    // Layout & tracking
    @State private var chapterLayouts: [Int: ChapterLayout] = [:]
    @State private var chapterFrames: [Int: CGRect] = [:]
    @State private var closing = false
    @State private var fingerDown = false
    /// The live viewport height — "the upper third" must mean this
    /// screen's third, not a phone's (a hardcoded 240 misplaces the
    /// position by half a screen on a 13" iPad).
    @State private var viewportHeight: CGFloat = 800
    /// The ribbon pulled far enough down to take the page home (I47).
    @State private var ribbonFarEnough = false
    /// How far that is, of the page's height, once the ribbon's own slack
    /// is taken up: less than the Wave's sweep asks, after the owner found
    /// the ribbon *"very difficult to pull"*.
    private static let ribbonHome: CGFloat = 0.12
    @State private var lastFuelRecord = Date.distantPast
    @State private var lastPositionSave = Date.distantPast
    /// A mark or a note opened to be answered (A77).
    @State private var marked: Marked?
    /// The book read aloud (A77).
    @State private var listener = Listener()
    /// The chapter being read aloud in turns (A80).
    @State private var turns: ReadingTurns?
    @State private var sharingOut: ScriptureChapter?
    /// Twenty seconds more: who is still in it is looked at again.
    @State private var turnsBeat = 0
    /// The book has been put on the shelf, and where the reader goes once
    /// its fire has become an ember (I46). Nil until one of the finishing's
    /// two controls is tapped.
    @State private var shelving: Shelving?
    /// The room's jar as it was when this book was put on the shelf.
    @State private var keptForJar: [JarEmber] = []
    /// Putting the book on the shelf, asked first (I47): it finishes the
    /// book for the whole room.
    @State private var shelvingQuestion: ConfirmState?

    private enum Shelving {
        /// "Put it on the shelf": back to the room.
        case shelf
        /// "Start another": back to the room, and into the chooser.
        case another
    }
    /// After a follow ends, the form quietly offers "back to where you
    /// were" for about two minutes from its end, then forgets (§4.2). The
    /// place is where you were when the follow began.
    @State private var followBackOffer: (address: VerseAddress, until: Date)?
    /// Asks the ScrollViewReader to go somewhere, from outside its closure.
    @State private var scrollCommand: Int?

    // Following (§4.2)
    /// Every follow gets its own number, so that following someone else —
    /// or the same person again — starts the loop afresh.
    @State private var followEpoch = 0
    /// Where the follow's mark sits, in its chapter's own space: the point
    /// a step puts at the top of the screen.
    @State private var followMark: FollowPlace?
    /// The follow's next move, for the page to make.
    @State private var followStep: FollowStep?
    /// The text, faded out for the length of a step under reduce motion.
    @State private var pageOpacity: Double = 1
    /// Everything following keeps between ticks. Never read by the body.
    @State private var followState = FollowLoopState()

    // Landing on a verse (deviation 7, I30)
    /// The verse the page has been sent to, and how far it has got.
    @State private var landing: Landing?
    /// Where the landing's mark sits in its chapter, in the chapter's own
    /// space: the point its second move puts at the top of the screen.
    @State private var landingMark: (chapter: Int, y: CGFloat)?
    /// The landing's next move, for the ScrollViewReader to make.
    @State private var landingMove: LandingMove?
    /// Makes the moves inside a chapter — a landing's second half, a
    /// follow's step, the rubber band's return — on the scroll view itself,
    /// by the distance measured from the chapter's frame (I40).
    @State private var pageScroller = PageScroller()
    /// Where a scroll to `.top` really puts a view, in the `.scrollView`
    /// space the page measures itself in: the safe area, give or take. Read
    /// off the first landing, which always starts from a known place.
    @State private var scrollTop: CGFloat?
    /// The scroll view's top inset — what `scrollTop` is taken to be until
    /// the page has seen it.
    @State private var topInset: CGFloat = 0
    /// The chapters the lazy stack has actually built. A chapter's lines can
    /// be aimed at only while it is here.
    @State private var chaptersOnPage: Set<Int> = []

    enum ComposerState: Equatable {
        case toolbar
        case write(VerseAddress)
        case speak(VerseAddress)

        /// The toolbar and the panel follow the selection as it moves.
        /// Write and speak take the focus, and the page lets go of it; the
        /// verse they are on stays held (A62).
        var followsSelection: Bool {
            switch self {
            case .toolbar: return true
            case .write, .speak: return false
            }
        }
    }

    /// A verse the page has been sent to: its own place when the book
    /// opens, a named place (a waiting row's note, the ribbon, a quoted
    /// verse, a notification), or the way back after a follow.
    ///
    /// A verse's line is only known once its chapter has been typeset, so a
    /// chapter that is not on the page is two moves: the chapter, then the
    /// line. Once there, the landing stops being a move and becomes a hold —
    /// the page says you are at that verse until a scroll carries the
    /// reading line off it.
    private struct Landing: Equatable {
        enum Approach: Equatable {
            /// The chapter was on the page already.
            case onPage
            /// The book has just opened on its first chapter, which is
            /// already where the page starts.
            case bookTop
            /// A chapter-length move first — down to it, arriving at its
            /// top, or up to it, arriving at its foot — and whether that has
            /// finished.
            case travelling(down: Bool, done: Bool)
        }
        var address: VerseAddress
        var animated: Bool
        var approach: Approach
        /// The verse's own move has been asked for.
        var placed = false
        /// There. The page is held at the verse from here on.
        var arrived = false
        /// Where `trackReading` found the reading line once the page came to
        /// rest: the hold lasts until it finds it somewhere else.
        var line: VerseAddress?
        /// A follow's landing under VoiceOver: arriving, it hands the
        /// listener the verse it came to.
        var speaks = false
        /// Where the page was when it was sent.
        var from: VerseAddress?
        /// Its chapter's words had not come when the page set off: it
        /// travelled to a placeholder a tenth of the chapter's height, so
        /// where it arrived says nothing about which way the verse is.
        var streamed = false

        /// The page moved for it: a chapter's travel, or the move to the
        /// line.
        var moved: Bool {
            if placed { return true }
            if case .travelling = approach { return true }
            return false
        }
    }

    private struct LandingMove: Equatable {
        enum Target: Equatable {
            case chapter(Int, UnitPoint)
            case mark
            /// The passage end below a chapter, where its card is.
            case passageEnd(Int)
        }
        var target: Target
        var animated: Bool
    }

    /// A chapter's passage end, as the ScrollViewReader knows it.
    private struct PassageEndMark: Hashable { var chapter: Int }

    /// What the follow loop is started and stopped by: who, which follow,
    /// and whether there is an open page in an app that is not in the
    /// background to carry. Coming back from the background starts it
    /// again, with a fresh guess — the last one has been running on for as
    /// long as the phone was away. A moment of `.inactive` — Control Center
    /// pulled down, a call's banner, Siri — is not away: the loop, and what
    /// it has learned of their pace, carries on.
    private struct FollowKey: Equatable {
        var person: UUID?
        var epoch: Int
        var open: Bool
        var active: Bool
    }

    private var followKey: FollowKey {
        FollowKey(
            person: model.followingPersonID, epoch: followEpoch,
            open: isOpen, active: scenePhase != .background)
    }

    /// How far above the reading line a landed verse's first line rests.
    /// Just above, not on it: the page counts a verse as yours once its
    /// first line has crossed the line, and a verse sitting exactly on it is
    /// a coin toss between two verses.
    private static let landingLead: CGFloat = 6
    /// The margin above the first chapter — also where the first chapter
    /// sits below the scroll view's top when the book opens.
    private static let pageTop: CGFloat = 26

    /// The margin the page gives either side (A69): outside the gutter, so
    /// notes stay beside their words, and never under the presence form,
    /// which keeps the trailing edge as it always has.
    private var pageMargin: CGFloat {
        ReadingTheme.margin(
            requested: model.settings.marginRequested, columnWidth: columnWidth,
            fontSize: CGFloat(model.settings.scriptureSize))
    }

    private var book: BibleBook? { Bible.book(id: reading.bookID) }
    /// Your own version, open book or finished (A60, reversing A42): a
    /// mark follows its original words into whatever each of you reads.
    private var translation: TranslationID { model.words(room: room) }
    private var bookText: ScriptureBookText? {
        model.scripture.book(reading.bookID, translation: translation)
    }
    /// Chapters of a licensed translation, as they stream in (§16.8) —
    /// kept by version as well as chapter, so changing version while the
    /// book is open never leaves the last one's words on the page.
    @State private var remoteChapters: [RemoteChapter: ScriptureChapter] = [:]

    private struct RemoteChapter: Hashable {
        var translation: TranslationID
        var chapter: Int
    }

    private func chapterContent(_ n: Int) -> ScriptureChapter? {
        bookText?.chapter(n) ?? remoteChapters[RemoteChapter(translation: translation, chapter: n)]
    }

    /// The links from this page's own text to the original words under it,
    /// verse by verse, for chapter `n` (A60): the bundled ones for a bundled
    /// version, or worked out on the phone from the chapter as it is held
    /// here. Nil where there are none to be had — a licensed chapter still
    /// coming — which everything that asks takes as "the whole verse".
    private func wordLinks(chapter n: Int) -> [Int: [AlignmentLink]]? {
        model.original.links(
            translation, bookID: reading.bookID, chapter: n, readerChapter: chapterContent(n))
    }

    /// What chapter `n` knows about its original words, for the line over
    /// the toolbar and the panel (A60, §7): the words, this page's links and
    /// text, and the Berean Standard's for a word this version folds into
    /// another.
    private func originalContext(chapter n: Int) -> OriginalContext {
        let pivot = translation == .bsb ? nil : model.scripture.book(reading.bookID, translation: .bsb)?.chapter(n)
        let page = chapterContent(n)
        return OriginalContext(
            bookID: reading.bookID, chapter: n,
            original: model.original.original(reading.bookID)?.chapter(n),
            readerLinks: wordLinks(chapter: n),
            readerTexts: page?.ownTexts() ?? [:],
            readerBreaks: page?.ownSpanBreaks() ?? [:],
            pivotLinks: pivot == nil ? nil : model.original.links(.bsb, bookID: reading.bookID, chapter: n),
            pivotTexts: pivot?.ownTexts() ?? [:],
            pivotBreaks: pivot?.ownSpanBreaks() ?? [:])
    }

    /// Whether following keeps this screen on: only while the person
    /// followed is in the room and not idle (A64).
    private var followKeepsScreenOn: Bool {
        // Nor while one of you is reading aloud: a turn is longer than a
        // minute, and nobody touches the page until it is over (A80).
        if turns?.turn != nil { return true }
        guard let following = model.followingPersonID else { return false }
        return model.presentPeople.contains { $0.id == following && !$0.isIdle }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(1...(book?.chapterCount ?? 1), id: \.self) { n in
                        chapterSection(n)
                            .id(n)
                        if n < (book?.chapterCount ?? 1) {
                            PassageEndView(
                                reading: reading,
                                margin: pageMargin,
                                chapter: n,
                                copyright: chapterContent(n)?.copyright,
                                nextChapterTitle: book?.chapterHeading(n + 1) ?? "\(n + 1)",
                                // Under reduce motion the page does not fly a
                                // chapter's length: it is simply there (§11).
                                // Going on is your own move, and a follow
                                // ends before it.
                                onContinue: {
                                    endFollow()
                                    endLanding()
                                    pageScroller.stop()
                                    withAnimation(RibbonMotion.settle(still: reduceMotion)) { proxy.scrollTo(n + 1, anchor: .top) }
                                },
                                onClose: { close() })
                            .id(PassageEndMark(chapter: n))
                        }
                    }
                    finishingSection
                }
                .padding(.top, Self.pageTop)
                // The width the page is set in, which its margin gives way
                // to (A69).
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columnWidth = $0 }
                // Behind the stack, where it can find the scroll view that
                // backs the page: the moves inside a chapter are made on it
                // (I40).
                .background {
                    PageScrollerProbe(scroller: pageScroller)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                // The measure: Scripture holds a readable line length on
                // any canvas — the reading surface is the product, and a
                // 150-character line is not reading.
                .readableColumn(maxWidth: 680)
                // The text alone fades for a step under reduce motion; the
                // presence form and the thread are not the page.
                .opacity(pageOpacity)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, offset in
                // The closing drag: pulled well past the top, the page
                // settles closed. Always duplicated by the Wave (§11).
                // Only a finger's pull closes — a momentum bounce doesn't.
                if offset < -90, fingerDown, !closing {
                    close()
                }
                watchForOwnScroll(offset)
                sayWhileScrolling()
                settleSoon()
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.containerSize.height
            } action: { _, height in
                if height > 0 {
                    viewportHeight = height
                    followState.viewportMeasured = true
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentInsets.top
            } action: { _, top in
                topInset = top
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentInsets.bottom
            } action: { _, bottom in
                followState.bottomInset = bottom
            }
            .onScrollPhaseChange { oldPhase, newPhase in
                fingerDown = newPhase == .interacting || newPhase == .tracking
                followState.phase = newPhase
                // A gesture is a drag that scrolls, and nothing less. A
                // finger resting on the page — a tap on a verse, a note's
                // mark, a long press to select — only holds the follow still
                // while it is there. A selection, once made, holds it for as
                // long as it is up (`pageIsBusy`).
                if newPhase == .tracking, oldPhase == .idle { followState.restAtTouch = restingPlace() }
                if newPhase == .interacting, oldPhase != .interacting { gestureBegan() }
                if oldPhase == .interacting, newPhase != .interacting { gestureEnded() }
                if newPhase == .idle {
                    followState.restAtTouch = nil
                    settleSoon()
                }
            }
            .onAppear {
                let position = address(of: openAt)
                openedAt = model.myPosition(in: reading)
                followState.isOpen = isOpen
                // A named place is your own going somewhere, and a follow
                // still running from before ends here (§4.2) — or it would
                // carry the page off the verse it was sent to.
                if openAt != nil { endFollow() }
                // Come here after somebody reading this book (A81).
                if let them = model.followingInto {
                    model.followingInto = nil
                    if openAt == nil { model.followingPersonID = them }
                }
                // On the verse, not the top of its chapter (deviation 7,
                // I30), or on the card. The page is rising while this
                // happens, so the moves are made without animation: it
                // arrives already there.
                go(to: openAt, opening: true)
                recordFuel()
                if !model.readingQuietly {
                    // The channel is the room's and is already open; this is
                    // the book's half — saying you are in it (§4.2).
                    Task {
                        await model.presence.present(
                            position: position, scrollFraction: 0,
                            isIdle: false, following: model.followingPersonID, activity: true)
                    }
                }
                // The same fact, told to the server for the phones the
                // socket cannot reach (S19, S24). Quietly, it tells nobody.
                model.bookAppeared(reading)
            }
            .onDisappear {
                // Another book opened over this one has already said where
                // you are, and whom you follow: this page going is not you
                // going (A81).
                if !model.isUnderAnother(reading) {
                    // Out of the book, still in the room: the line stays open
                    // so the room keeps hearing about itself.
                    Task { await model.presence.withdraw() }
                    // A follow does not outlive its page. Leaving the book is
                    // the untrack, which says it.
                    if model.followingPersonID != nil { model.followingPersonID = nil }
                    UIApplication.shared.isIdleTimerDisabled = false
                }
                model.bookDisappeared(reading)
                followState.settleTask?.cancel()
                followState.settleTask = nil
            }
            .onChange(of: isOpen) { _, open in
                followState.isOpen = open
                // Let up from the pull: where the page is can be said now.
                if open { settleSoon() }
            }
            // While you follow someone who is here and reading, the phone
            // does not lock: a follow that went dark every minute was
            // following nobody (A64). Not once they are idle, or gone.
            .onChange(of: followKeepsScreenOn, initial: true) { _, awake in
                UIApplication.shared.isIdleTimerDisabled = awake
            }
            .onChange(of: model.channelOpens) { _, _ in
                // The room's line is back after the app was away. The
                // announcement it kept goes up with the join; this says
                // where the page is now, if that has changed since. Not
                // activity: this is asked on every return to the app, a
                // glance at Control Center included, and a still reader is
                // still. Coming back from a suspension is the join's to
                // count as being here.
                presentHere(activity: false)
            }
            .onChange(of: model.readingQuietly) { _, quietly in
                if quietly {
                    model.sayIveLeft()
                } else {
                    model.sayImReading()
                }
                let position = latestAddress ?? model.myPosition(in: reading)
                let fraction = followState.lastFraction
                let following = model.followingPersonID
                Task {
                    if quietly {
                        await model.presence.withdraw()
                    } else {
                        await model.presence.present(
                            position: position, scrollFraction: fraction,
                            isIdle: false, following: following, activity: true)
                    }
                }
                if !quietly { settleSoon() }
            }
            .onChange(of: scrollCommand) { _, command in
                if let command {
                    // A chapter chosen: it is somewhere else now, and a
                    // landing lets go.
                    endLanding()
                    pageScroller.stop()
                    withAnimation(RibbonMotion.settle(still: reduceMotion)) {
                        proxy.scrollTo(command, anchor: .top)
                    }
                    scrollCommand = nil
                }
            }
            .onChange(of: landingMove) { _, move in
                guard let move else { return }
                landingMove = nil
                followState.movingUntil = Date().addingTimeInterval(3)
                if case .mark = move.target {
                    // The verse's own move, inside its chapter: by the
                    // distance the page measures, on the scroll view itself
                    // (I40) — the proxy never found a mark inside a row.
                    let duration = move.animated && !reduceMotion ? RibbonMotion.settleDuration : 0
                    pageScroller.move(by: landingDistance(landingMark) ?? 0, duration: duration) {
                        followState.movingUntil = Date().addingTimeInterval(0.15)
                        landingMoved(move)
                    }
                    return
                }
                // A move of ours still under way would set the page back on
                // its next frame, from wherever the proxy puts it.
                pageScroller.stop()
                withAnimation(move.animated ? RibbonMotion.settle(still: reduceMotion) : nil) {
                    switch move.target {
                    case .chapter(let n, let anchor):
                        proxy.scrollTo(n, anchor: anchor)
                    case .mark:
                        break
                    case .passageEnd(let n):
                        proxy.scrollTo(PassageEndMark(chapter: n), anchor: .top)
                    }
                } completion: {
                    // Straight away when nothing animated, at the end of the
                    // ease when something did.
                    followState.movingUntil = Date().addingTimeInterval(0.15)
                    landingMoved(move)
                }
            }
            .onChange(of: followStep) { _, step in
                if let step { take(step) }
            }
            .onChange(of: openAt) { _, target in
                // A named place asked for while the book is already open — a
                // notification tapped over the page (S19). This page used to
                // stay where it was. It goes there now as it would have
                // opened there: at once, the way Android has always taken
                // it. Going somewhere is your own move, so a follow ends
                // (§4.2).
                guard let target else { return }
                endFollow()
                go(to: target, opening: false)
            }
            .task(id: followKey) {
                await carryThePage(followKey)
            }
            .task(id: "\(reading.bookID)/\(translation.rawValue)") {
                // The book's original words, the Berean Standard's text and
                // links a word may be rendered from, and those of every
                // bundled version read here, which the panel sets beside
                // yours — read off the main thread before anything is held.
                // A book of Hebrew is a megabyte, and decoding it under the
                // finger would stall the lift it is meant to sit under (A60).
                let original = model.original
                let scripture = model.scripture
                let bookID = reading.bookID
                let page = translation
                var versions: Set<TranslationID> = [.bsb]
                for member in model.members(of: room) {
                    if let person = model.person(member.personID) { versions.insert(person.translation) }
                }
                versions.remove(translation)
                let bundled = versions.filter { TranslationRegistry.isBundled($0) }
                await Task.detached(priority: .utility) {
                    _ = original.original(bookID)
                    // This page's own links too: the reading line asks for
                    // them on every report it sends, and the grammar's long
                    // forms, which every word in the panel is read out with.
                    _ = original.alignment(bookID, translation: page)
                    _ = original.parsings
                    for version in bundled {
                        _ = scripture.book(bookID, translation: version)
                        _ = original.alignment(bookID, translation: version)
                    }
                }.value
            }
        }
        .overlay {
            // The ribbon, down the page to where you are (I47). Not over
            // the finishing, where the fire becomes its ember.
            PageRibbon(
                hidden: ribbonArriving || shelving != nil,
                columnWidth: columnWidth, margin: pageMargin,
                onOpen: { showRibbonList = true },
                onPull: { down in
                    guard !closing else { return }
                    // Under reduce motion a page the size of the screen
                    // does not travel (§11): it waits, and fades when the
                    // pull is far enough.
                    if !reduceMotion { onDrop(down) }
                    // Far enough to go home, felt as it is passed — and
                    // again if it is taken back.
                    let far = down > viewportHeight * Self.ribbonHome
                    if far != ribbonFarEnough {
                        ribbonFarEnough = far
                        Haptics.shared.ribbonFarEnough()
                    }
                },
                onSway: { across, at in
                    guard !closing, !reduceMotion else { return }
                    onDropSway(across, at)
                },
                onLetGo: { down, speed in
                    ribbonFarEnough = false
                    guard !closing else { return }
                    if down > viewportHeight * Self.ribbonHome || (speed > 450 && down > 20) {
                        close(downAt: max(0, speed))
                    } else {
                        onDropCancelled(speed)
                    }
                },
                onClose: { close() })
            .animation(RibbonMotion.settle, value: shelving != nil)
        }
        .overlay(alignment: .trailing) {
            if !room.isPaused {
                PresenceForm(
                    room: room, onFollow: follow,
                    onExpand: { open in followState.panelOpen = open })
                    .padding(.trailing, 0)
            }
        }
        .overlay(alignment: .topTrailing) {
            ZStack {
                if model.followingPersonID != nil {
                    FollowThread()
                        .transition(.opacity)
                }
            }
            // The thread is drawn in and let go of, never switched: it
            // fades both ways, reduce motion or not.
            .animation(RibbonMotion.arrive, value: model.followingPersonID != nil)
        }
        .overlay(alignment: .bottom) {
            bottomChrome
                // What the chrome covers is not what the page shows: the
                // bottom of your screen, for whoever follows you, is above it.
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    followState.chromeHeight = height
                }
        }
        .room()
        .preferredColorScheme(.dark)
        .sheet(item: $marked) { one in
            MarkSheet(room: room, reading: reading, marked: one) {
                let verse = one.range.start
                // Once the sheet has gone: two things opening at once is
                // one of them lost.
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.45))
                    openOriginal(chapter: verse.chapter, verse: verse.verse)
                }
            }
        }
        .onChange(of: listener.place) { _, place in
            withAnimation(RibbonMotion.arrive) { heldVerse = place }
            if let place { keepInView(place) }
        }
        .onChange(of: listener.with.flatMap { model.listeningHeard[$0]?.at }) { _, theirs in
            if let theirs, theirs.bookID == reading.bookID {
                listener.theyAreAt(theirs)
            } else if listener.with != nil {
                listener.stop()
            }
        }
        .onDisappear {
            listener.stop()
            if turns != nil { model.sayTurns(nil) }
        }
        .sheet(item: $sharingOut) { chapter in
            TurnsSheet(room: room, bookID: reading.bookID, chapter: chapter) { take($0) }
        }
        .onChange(of: turns) { old, new in
            model.sayTurns(new)
            guard let new, let turn = new.turn else { return }
            guard old?.id != new.id || old?.chapter != new.chapter || old?.now != new.now else { return }
            let verse = VerseAddress(bookID: new.bookID, chapter: new.chapter, verse: turn.first)
            if new.split == .verse { keepInView(verse) } else { land(at: verse, animated: true, keepingYourPlace: false) }
        }
        .onChange(of: turns.flatMap { model.turns(after: $0) }) { _, newer in
            if let newer { withAnimation(RibbonMotion.arrive) { turns = newer } }
        }
        .task(id: turns?.id) {
            guard turns != nil else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                guard !Task.isCancelled, let turns else { return }
                model.sayTurns(turns)
                turnsBeat += 1
            }
        }
#if DEBUG
        .task {
            // The states a photograph cannot tap its way to.
            let verse = VerseAddress(bookID: reading.bookID, chapter: 2, verse: 4)
            guard let scene = SampleScene.asked else { return }
            try? await Task.sleep(for: .seconds(2.5))
            switch scene {
            case .selecting: land(at: verse, animated: false); select(.whole(4), chapter: 2)
            case .hebrew: openOriginal(chapter: 2, verse: 4)
            case .hebrewWord:
                showOriginal(
                    VerseRange(bookID: reading.bookID, chapter: 2, startVerse: 4, endVerse: 4),
                    chapter: 2, word: .init(verse: 4, index: 11))
            case .openNote: land(at: verse, animated: false); toggleNote(at: verse)
            case .listening: listen(at: verse)
            case .turns, .turnsTheirs:
                if let me = model.me?.id, let chapter = turnsChapter(2),
                   let other = model.members(of: room).map(\.personID).first(where: { $0 != me }) {
                    take(ReadingTurns(
                        of: chapter, in: reading.bookID, by: scene == .turns ? .passage : .part,
                        people: [me, other], from: scene == .turns ? 0 : 1))
                }
            case .laid: land(at: verse, animated: false); model.layTheRibbon(in: reading, at: verse)
            default: break
            }
        }
#endif
        .fullScreenCover(item: $original) { shown in
            OriginalPage(
                shown: shown, room: room, translation: translation, alsoSaid: alsoSaid,
                onGo: { address in
                    original = nil
                    clearSelection()
                    endFollow()
                    land(at: address, animated: true)
                },
                onClose: { original = nil })
        }
        .sheet(isPresented: $showChapters) {
            ChaptersSheet(reading: reading, currentChapter: currentChapter) { chapter in
                showChapters = false
                // A chapter chosen is your own going somewhere: a follow ends
                // before the page moves.
                endFollow()
                scrollCommand = chapter
            }
        }
        .sheet(isPresented: $showRibbonList) {
            RibbonListSheet(
                room: room, reading: reading, chapter: currentChapter,
                translation: translation
            ) { address in
                showRibbonList = false
                // Going there is your own move: a follow ends first.
                endFollow()
                land(at: address, animated: true)
            }
        }
        .confirm(askDialog, dismissTitle: Copy.dontTellMe)
        .confirm($shelvingQuestion, dismissTitle: Copy.notYet)
        .onChange(of: model.isOnline) { _, online in
            // Connectivity back: the chapters that would not come are
            // asked for again, once, without a tap.
            if online, !chapterFailed.isEmpty {
                for n in chapterFailed { chapterAttempts[n, default: 0] += 1 }
                chapterFailed = []
            }
        }
    }

    /// The chapter whose top has crossed the upper third — where you are.
    /// As the page reports it rather than as last saved: a page held where
    /// it was sent saves nothing until you move (I30), and the running head
    /// still has to name the chapter on the screen.
    private var currentChapter: Int {
        headChapter ?? model.myPosition(in: reading).chapter
    }

    /// "Tell you when Ruth leaves a note?" — §6.1's exact question, asked
    /// once. Two answers and no third: "Not now" only exists in apps that
    /// intend to ask again, and this one does not. On "Tell me" the system
    /// prompt follows; on "Don't" it never appears. Either way the app
    /// remembers that it asked.
    private var askDialog: Binding<ConfirmState?> {
        Binding(
            get: {
                guard askAboutNotifications, let name = model.whoTheAskIsAbout(in: room) else { return nil }
                return ConfirmState(question: Copy.tellYouWhen(name), choices: [
                    ConfirmChoice(Copy.tellMe) {
                        askAboutNotifications = false
                        Task { await model.askForNotifications() }
                    },
                ])
            },
            set: { state in
                if state == nil {
                    model.markAskedAboutNotifications()
                    askAboutNotifications = false
                }
            })
    }

    private func considerAsking() {
        if model.shouldAskAboutNotifications(in: room) { askAboutNotifications = true }
    }

    // MARK: Chapters

    @ViewBuilder
    private func chapterSection(_ n: Int) -> some View {
        if let chapter = chapterContent(n) {
            ZStack(alignment: .topLeading) {
                ChapterTextView(
                    chapter: chapter,
                    translation: translation,
                    runningHead: book?.chapterHeading(n) ?? "\(reading.bookID) \(n)",
                    theme: ReadingTheme(
                        model.settings, boldText: legibilityWeight == .bold,
                        dynamicTypeSize: dynamicTypeSize, columnWidth: columnWidth),
                    marks: marks(chapter: n),
                    justMarked: justMarked,
                    heldVerse: heldVerse?.chapter == n ? heldVerse?.verse : nil,
                    lit: lit(in: n),
                    openNote: openNote(in: n),
                    isFirstChapter: n == 1,
                    showMarginHint: !model.state.hasSeenMarginHint && n == 1,
                    handle: page(n),
                    onLayout: { layout in
                        chapterLayouts[n] = layout
                        continueLanding(in: n)
                        settleSoon()
                    },
                    onSelection: { ends, held in selectionChanged(ends, held: held, chapter: n) },
                    onVerseNumber: { verse in tapVerseNumber(chapter: n, verse: verse) },
                    onLetGo: { clearSelection() },
                    onTapVerse: { verse in tapVerse(chapter: n, verse: verse) },
                    onLeaveSomethingHere: { verse in select(.whole(verse), chapter: n) },
                    onOriginalWords: { verse in openOriginal(chapter: n, verse: verse) },
                    onMarkDrawn: { justMarked = nil },
                    onNoteSlot: { y in noteSlotY[n] = y })

                originalName(over: n)
                laidRibbon(chapter: n)
                gutterMarks(chapter: n)
                openNoteCard(chapter: n)
            }
            .coordinateSpace(name: "chapter")
            .onGeometryChange(for: CGRect.self) { geometry in
                geometry.frame(in: .scrollView)
            } action: { frame in
                chapterFrames[n] = frame
                continueLanding(in: n)
                trackReading(chapter: n, frame: frame)
            }
            .onAppear { _ = chaptersOnPage.insert(n) }
            .onDisappear { _ = chaptersOnPage.remove(n) }
            .padding(.bottom, 8)
        } else if let licensed = TranslationRegistry.translation(for: translation), !licensed.isBundled {
            // A licensed translation's chapter, genuinely fetching (S02):
            // the running head appears and the body fades in — no
            // skeleton lines, which read as fake text. If it would not
            // come, the page says so where the words would be, and offers
            // the one thing that helps (A45).
            VStack(alignment: .leading, spacing: 18) {
                QuietLine(
                    book?.chapterHeading(n) ?? "\(reading.bookID) \(n)",
                    color: Palette.text.opacity(0.4))
                if chapterFailed.contains(n) {
                    Text(Copy.chapterWouldntCome(book?.name ?? reading.bookID))
                        .font(RibbonType.ui(16))
                        .foregroundStyle(Palette.muted)
                    QuietControl(title: Copy.tryAgain) {
                        chapterFailed.remove(n)
                        chapterAttempts[n, default: 0] += 1
                    }
                } else {
                    Spacer().frame(height: 320)
                }
            }
            .padding(.leading, 36 + pageMargin)
            .padding(.trailing, 26 + pageMargin)
            .task(id: "\(licensed.id.rawValue)/\(chapterAttempts[n, default: 0])") {
                let address = VerseAddress(bookID: reading.bookID, chapter: n, verse: 1)
                if let chapter = await model.scripture.ensureRemoteChapter(address, translation: licensed) {
                    withAnimation(RibbonMotion.arrive) {
                        remoteChapters[RemoteChapter(translation: licensed.id, chapter: n)] = chapter
                        chapterFailed.remove(n)
                    }
                } else if !Task.isCancelled {
                    withAnimation(RibbonMotion.arrive) { _ = chapterFailed.insert(n) }
                }
            }
        } else {
            // Text is local or it isn't shown (S02): with bundled
            // translations this is unreachable, but the state exists.
            Text(Copy.bookNotDownloaded(book?.name ?? reading.bookID))
                .font(RibbonType.ui(16))
                .foregroundStyle(Palette.muted)
                .padding(40)
        }
    }

    /// The page of a chapter, kept across re-evaluations.
    private func page(_ n: Int) -> ChapterPageHandle {
        if let existing = pages[n] { return existing }
        let handle = ChapterPageHandle()
        DispatchQueue.main.async { pages[n] = handle }
        return handle
    }

    /// Every mark on a chapter, piece by piece. A phrase lands where its
    /// author put it for a reader on the author's version (A41g), and on
    /// the same original words in any other (A60) — which may be two or
    /// three stretches of a verse, where a version puts the words in a
    /// different order, each drawn in the mark's ink. Where the words cannot
    /// be matched, the whole verse, which is what the address alone
    /// promises. One mark's pieces never overlap, so they never deepen
    /// each other's wash.
    private func marks(chapter: Int) -> [VerseMark] {
        let highlights = model.highlights(in: reading, chapter: chapter)
        guard !highlights.isEmpty else { return [] }
        // Only a phrase made in another version needs the words worked out;
        // the common case — whole verses, or your own version — never
        // reads a link.
        let needsWords = highlights.contains {
            !$0.range.isWholeVerses && $0.range.charTranslation != translation
        }
        let readerLinks = needsWords ? wordLinks(chapter: chapter) : nil
        let readerTexts = needsWords ? (chapterContent(chapter)?.ownTexts() ?? [:]) : [:]
        let source = needsWords ? model.original.source : nil
        // Asked once per version a mark was made in, not once per mark: a
        // licensed one not yet on this phone is a look at the disk each time.
        var linksByAuthor: [TranslationID: [Int: [AlignmentLink]]?] = [:]
        var result: [VerseMark] = []
        for highlight in highlights {
            let range = highlight.range
            // The author's links let a mark made before marks carried words
            // follow them all the same — needed only where the mark carries
            // none counted in this numbering. A licensed version's are to be
            // had only if its chapter is on this phone.
            let carriesWords = source != nil && range.wordsSource == source
            let authorLinks = range.charTranslation.flatMap { (authored: TranslationID) -> [Int: [AlignmentLink]]? in
                guard needsWords, !carriesWords, authored != translation else { return nil }
                if let known = linksByAuthor[authored] { return known }
                let found = model.original.links(
                    authored, bookID: reading.bookID, chapter: chapter,
                    readerChapter: authoredChapter(authored, chapter: chapter))
                linksByAuthor[authored] = .some(found)
                return found
            }
            let spans = OriginalWords.resolve(
                range, reader: translation, readerLinks: readerLinks, readerTexts: readerTexts,
                source: source, authorLinks: authorLinks)
            for span in spans {
                result.append(VerseMark(
                    id: highlight.id, verse: span.verse, from: span.from, to: span.to,
                    ink: highlight.ink, mine: highlight.authorID == model.me?.id))
            }
        }
        return result
    }

    /// A chapter as another version has it, if this phone holds it: a
    /// bundled version always, a licensed one only if it has streamed here.
    private func authoredChapter(_ version: TranslationID, chapter: Int) -> ScriptureChapter? {
        guard let licensed = TranslationRegistry.translation(for: version), !licensed.isBundled else {
            return model.scripture.book(reading.bookID, translation: version)?.chapter(chapter)
        }
        return model.scripture.cachedRemoteChapter(
            VerseAddress(bookID: reading.bookID, chapter: chapter, verse: 1), translation: licensed)
    }

    private func openNote(in chapter: Int) -> (verse: Int, height: CGFloat)? {
        guard let openNoteVerse, openNoteVerse.chapter == chapter else { return nil }
        return (openNoteVerse.verse, noteCardHeight)
    }

    // MARK: The book's own name

    /// Across from the chapter's name, the book's in the language it was
    /// written in, where there is room for both.
    @ViewBuilder
    private func originalName(over n: Int) -> some View {
        let title = OriginalTitle.of(reading.bookID)
        let heading = book?.chapterHeading(n) ?? ""
        let hinted = n == 1 && !model.state.hasSeenMarginHint
        if !hinted, !dynamicTypeSize.isAccessibilitySize, heading.count + title.text.count < 19 {
            Text(title.text)
                .font(RibbonType.original(title.hebrew ? 30 : 22, hebrew: title.hebrew))
                .foregroundStyle(PageInk.muted)
                .lineLimit(1)
                .frame(height: RibbonType.uiLiterata(40, weight: 500).lineHeight)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 26 + pageMargin)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: The ribbon, laid (A77)

    /// Your ribbon where you laid it, lying in from the page's edge at the
    /// verse. Tapped, it is lifted.
    @ViewBuilder
    private func laidRibbon(chapter: Int) -> some View {
        if let laid = model.laidRibbon(in: reading), laid.chapter == chapter,
           let y = chapterLayouts[chapter]?.verseFirstLineY[laid.verse], let me = model.me {
            Menu {
                Button(Copy.liftRibbon) {
                    withAnimation(RibbonMotion.settle) { model.liftTheRibbon(in: reading) }
                }
            } label: {
                LogoRibbon()
                    .fill(model.ribbonInk(of: me.id, in: room).color)
                    .frame(width: 14, height: 40)
                    .rotationEffect(.degrees(90), anchor: .center)
                    .frame(width: 44, height: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.liftRibbon)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .offset(y: y - 22)
            .transition(.opacity)
        }
    }

    // MARK: Listening (A77)

    /// Start reading aloud: from the verse at the reading line, or from
    /// where somebody already is.
    private func listen(with person: UUID? = nil, at place: VerseAddress? = nil) {
        listener.words = { address in
            chapterContent(address.chapter)?.text(forVerse: address.verse)
        }
        listener.after = { address in
            guard let verses = chapterContent(address.chapter)?.verseNumbers else { return nil }
            if let next = verses.first(where: { $0 > address.verse }) {
                return VerseAddress(bookID: address.bookID, chapter: address.chapter, verse: next)
            }
            guard address.chapter < (book?.chapterCount ?? 0),
                  let first = chapterContent(address.chapter + 1)?.verseNumbers.first
            else { return nil }
            return VerseAddress(bookID: address.bookID, chapter: address.chapter + 1, verse: first)
        }
        listener.tell = { [model] in model.sayListening(at: $0) }
        endFollow()
        clearSelection()
        turns = nil
        listener.start(at: place ?? latestAddress ?? model.myPosition(in: reading), with: person)
    }

    // MARK: Taking turns (A80)

    /// A chapter to share out: this page's own, or the Berean's while a
    /// licensed one is still coming.
    private func turnsChapter(_ n: Int) -> ScriptureChapter? {
        chapterContent(n) ?? model.scripture.book(reading.bookID, translation: .bsb)?.chapter(n)
    }

    /// Start one, or join one.
    private func take(_ made: ReadingTurns?) {
        listener.stop()
        endFollow()
        clearSelection()
        withAnimation(RibbonMotion.arrive) { turns = made }
    }

    /// Whether whoever is reading has it on a phone of their own. Asked
    /// again at every beat, since a phone that has gone says nothing.
    private func isHere(_ reader: UUID?, in turns: ReadingTurns) -> Bool {
        guard turnsBeat >= 0, let reader else { return false }
        return model.inTurns(turns.id).contains(reader)
    }

    private func passTheTurn() {
        // A chapter each: the next person's chapter, not a stop between.
        if let turns, turns.isLast, turns.split == .chapter, turnsChapter(turns.chapter + 1) != nil {
            nextChapterInTurns()
        } else {
            withAnimation(RibbonMotion.arrive) { turns?.pass() }
        }
    }

    private func nextChapterInTurns() {
        guard let turns, let chapter = turnsChapter(turns.chapter + 1) else { return }
        withAnimation(RibbonMotion.arrive) { self.turns?.goOn(to: chapter) }
    }

    /// The verses being read aloud in a chapter, by a voice or by one of
    /// you. Everything else steps back. Nil when nothing is being read;
    /// verse 0, which no chapter has, when it is being read elsewhere.
    private func lit(in n: Int) -> ClosedRange<Int>? {
        if let turns {
            guard let turn = turns.turn else { return nil }
            return turns.chapter == n ? turn.verses : 0...0
        }
        guard let place = listener.place else { return nil }
        return place.chapter == n ? place.verse...place.verse : 0...0
    }

    /// The page turns itself only when the verse has left the part of it
    /// that is easy to read.
    private func keepInView(_ place: VerseAddress) {
        if let frame = chapterFrames[place.chapter], let y = chapterLayouts[place.chapter]?.verseFirstLineY[place.verse] {
            let at = frame.minY + y
            if at > 90, at < viewportHeight * 0.68 { return }
        }
        land(at: place, animated: true, keepingYourPlace: false)
    }

    // MARK: Gutter (left edge — notes only)

    @ViewBuilder
    private func gutterMarks(chapter: Int) -> some View {
        let layout = chapterLayouts[chapter] ?? ChapterLayout()
        let byVerse = Dictionary(grouping: model.notes(in: reading, chapter: chapter), by: \.verse.verse)
        ForEach(byVerse.keys.sorted(), id: \.self) { verse in
            if let y = layout.verseFirstLineY[verse], let stack = byVerse[verse] {
                GutterStack(notes: stack, roomID: room.id) {
                    toggleNote(at: VerseAddress(bookID: reading.bookID, chapter: chapter, verse: verse))
                }
                .position(x: pageMargin + 25, y: y)
                // A note opening above moves the verses under it down over
                // 400 ms (S04, I32), and their marks go with them rather
                // than arriving first.
                .animation(RibbonMotion.settle(still: reduceMotion), value: y)
            }
        }
    }

    private struct GutterStack: View {
        @Environment(AppModel.self) private var model
        let notes: [Note]
        let roomID: UUID
        var onTap: () -> Void

        var body: some View {
            VStack(spacing: 4) {
                // Up to three marks stack; beyond that, three plus a dot
                // triplet (§4.4). Announced by author, never by count (§11).
                ForEach(notes.prefix(3)) { note in
                    NoteMark(
                        kind: note.kind,
                        ink: model.membership(of: note.authorID, in: roomID)?.ink ?? model.lastUsedInk,
                        found: note.foundBy.contains(model.me?.id ?? UUID()),
                        mine: note.authorID == model.me?.id,
                        pending: note.isPending)
                }
                if notes.count > 3 {
                    HStack(spacing: 1.5) {
                        ForEach(0..<3, id: \.self) { _ in
                            Circle().fill(Palette.muted).frame(width: 2, height: 2)
                        }
                    }
                }
            }
            .contentShape(Rectangle().inset(by: -16))
            .onTapGesture(perform: onTap)
            .accessibilityElement()
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAddTraits(.isButton)
        }

        private var accessibilityLabel: String {
            // §11, exactly: "Note from Ruth, verse 9, not yet found." A
            // stack announces by author and never by count.
            let names = notes.filter { $0.authorID != model.me?.id }.compactMap { model.person($0.authorID)?.name }
            let unfound = notes.contains { !$0.foundBy.contains(model.me?.id ?? UUID()) && $0.authorID != model.me?.id }
            return Copy.marginNotes(
                authors: Set(names).sorted(), verse: notes.first?.verse.verse ?? 0,
                several: notes.count > 1, unfound: unfound)
        }
    }

    @ViewBuilder
    private func openNoteCard(chapter: Int) -> some View {
        if let address = openNoteVerse, address.chapter == chapter,
           let slotY = noteSlotY[chapter] {
            let stack = model.notes(in: reading, chapter: chapter).filter { $0.verse.verse == address.verse }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(stack) { note in
                    NoteCard(
                        note: note,
                        author: model.person(note.authorID),
                        authorInk: model.membership(of: note.authorID, in: room.id)?.ink ?? .clay,
                        onTakeBack: {
                            model.takeBack(note)
                            if stack.count <= 1 { closeNote() }
                        },
                        onEdit: {
                            editingNote = note
                            withAnimation(RibbonMotion.arrive) { composer = .write(note.verse) }
                        },
                        onAnswer: model.mayExchange(in: room) ? { marked = .note(note) } : nil)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 36 + pageMargin)
            .padding(.trailing, 26 + pageMargin)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                if abs(height - noteCardHeight) > 1 { noteCardHeight = height }
            }
            .offset(y: slotY)
            .transition(.opacity)
        }
    }

    // MARK: Bottom chrome — the way out, or the composer

    @ViewBuilder
    private var bottomChrome: some View {
        switch composer {
        case .toolbar:
            SelectionChrome(
                selection: selection,
                room: room,
                originalContext: { originalContext(chapter: $0) },
                onHighlight: { range, chapter, ink in highlight(range, chapter: chapter, ink: ink) },
                // The toolbar gives way to what it opened: a cross-fade in
                // the same place, rather than a cut. The verse stays held,
                // drawn by the page; the system's selection is let go of, so
                // its handles cannot move under a composer — speak takes no
                // focus from the page — and the page says nothing new.
                onWrite: { address in
                    withAnimation(RibbonMotion.arrive) {
                        heldVerse = address
                        composer = .write(address)
                    }
                    pages[address.chapter]?.clearSelection()
                },
                onSpeak: { address in
                    withAnimation(RibbonMotion.arrive) {
                        heldVerse = address
                        composer = .speak(address)
                    }
                    pages[address.chapter]?.clearSelection()
                },
                // One verse, and only that verse, on a page of its own (I48).
                onOriginal: { word in
                    if let range = selection.range, let chapter = selection.chapter {
                        showOriginal(range, chapter: chapter, word: word)
                    }
                },
                onWholeVerses: { range, chapter in select(PageEnds(range).wholeVerses, chapter: chapter) },
                onLay: reading.isFinished ? nil : { address in
                    withAnimation(RibbonMotion.settle) { model.layTheRibbon(in: reading, at: address) }
                    Haptics.shared.ribbonFarEnough()
                    clearSelection()
                })
            .background { intoTheDark }
        case .write(let address):
            WriteComposer(
                verse: address,
                initialText: editingNote?.body ?? "",
                identity: editingNote?.id.uuidString ?? address.formatted,
                onSave: { body in
                    if let note = editingNote {
                        model.editWrittenNote(note, body: body)
                    } else {
                        model.leaveWrittenNote(body, at: address, in: reading)
                        considerAsking()
                    }
                    editingNote = nil
                    clearSelection()
                },
                onCancel: { editingNote = nil; clearSelection() })
            .padding(.bottom, 10)
            .transition(.opacity)
        case .speak(let address):
            SpeakControl(
                ink: model.inkForNewHighlight(in: room) ?? model.lastUsedInk,
                recorder: recorder,
                onKeep: { url, waveform in
                    model.leaveVoiceNote(audioURL: url, waveform: waveform, at: address, in: reading)
                    considerAsking()
                    clearSelection()
                },
                onDismiss: { clearSelection() })
            .padding(.horizontal, 40)
            .padding(.bottom, 14)
            .readableColumn()
            .transition(.opacity)
        case nil:
            VStack(spacing: 10) {
                // After a follow ends: the quiet offer back, for about two
                // minutes, then it forgets (§4.2).
                if let offer = followBackOffer,
                   Date() < offer.until,
                   model.followingPersonID == nil {
                    QuietControl(title: Copy.backToWhereYouWere) {
                        // Where you were is a verse, not the top of its
                        // chapter (I30).
                        land(at: offer.address, animated: true)
                        withAnimation(RibbonMotion.arrive) { followBackOffer = nil }
                    }
                    .transition(.opacity)
                    .task(id: offer.until) {
                        // It forgets on its own, when the two minutes are
                        // up — not whenever the page next happens to redraw.
                        try? await Task.sleep(for: .seconds(max(0, offer.until.timeIntervalSinceNow)))
                        guard !Task.isCancelled else { return }
                        withAnimation(RibbonMotion.arrive) { followBackOffer = nil }
                    }
                }
                if let turns {
                    TurnsBar(
                        room: room, turns: turns,
                        readerIsHere: isHere(turns.reader, in: turns),
                        next: turnsChapter(turns.chapter + 1).flatMap { book?.chapterHeading($0.n) },
                        onPass: passTheTurn,
                        onNext: nextChapterInTurns,
                        onStop: { withAnimation(RibbonMotion.arrive) { self.turns = nil } })
                        .transition(.opacity)
                } else if listener.place != nil {
                    ListeningBar(listener: listener, alongside: listeningAlongside)
                        .transition(.opacity)
                } else {
                    if let one = model.turnsOffered(in: reading.bookID) {
                        offer(Copy.takeTurnsWith(model.otherName(one.person) ?? Copy.someone), "person.wave.2") {
                            take(one.turns)
                        }
                    } else if let one = model.listening(to: reading.bookID), one.person != model.me?.id {
                        offer(Copy.listenAlong(model.otherName(one.person) ?? Copy.someone), "headphones") {
                            listen(with: one.person, at: one.at)
                        }
                    }
                    footBar
                }
            }
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity)
            .background {
                intoTheDark
            }
            .animation(RibbonMotion.arrive, value: model.followingPersonID == nil)
        }
    }

    /// Whoever is in it with you: who you joined, or whoever is here while
    /// yours is being read.
    private var listeningAlongside: [String] {
        if let with = listener.with { return [model.otherName(with) ?? Copy.someone] }
        return []
    }

    /// The words go into the dark before they reach whatever is at the foot,
    /// and none of them come out under it.
    private var intoTheDark: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [Palette.ground.opacity(0), Palette.ground], startPoint: .top, endPoint: .bottom)
                .frame(height: 60)
            Palette.ground
        }
        .padding(.top, -36)
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
    }

    /// Something somebody else has begun that you could be in.
    private func offer(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(RibbonType.uiMedium(17))
                .foregroundStyle(BookCloth.ink)
                .padding(.horizontal, 18)
                .frame(minHeight: 48)
                .background(Palette.text, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
        }
        .buttonStyle(.pressable)
        .transition(.opacity)
    }

    /// The book aloud: read to you, or by you in turns when there is anybody
    /// to take turns with.
    @ViewBuilder
    private var readAloud: some View {
        let mark = Image(systemName: "speaker.wave.2")
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(Palette.text)
            .frame(width: 52, height: 52)
            .contentShape(Rectangle())
        if model.members(of: room).count > 1, let chapter = turnsChapter(currentChapter) {
            Menu {
                Button { listen() } label: { Label(Copy.listenToIt, systemImage: "headphones") }
                Button { sharingOut = chapter } label: { Label(Copy.takeTurns, systemImage: "person.wave.2") }
            } label: { mark }
            .accessibilityLabel(Copy.readAloud)
        } else {
            Button { listen() } label: { mark }
                .buttonStyle(.pressable)
                .accessibilityLabel(Copy.listen)
        }
    }

    /// The foot of the page (I48): the way out, where you are and the way to
    /// anywhere else, and the book read aloud. One bar, each a finger wide.
    private var footBar: some View {
        HStack(spacing: 0) {
            Button { close() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.text)
                    .frame(width: 52, height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            // Held and swept up, the page goes home with the finger (I46):
            // a quarter of the way up, or a flick, and it is gone; short of
            // that, it settles back.
            .gesture(HomeSweep(
                onChanged: { up in
                    guard !closing else { return }
                    onLift(up)
                },
                onEnded: { up, speed in
                    guard !closing else { return }
                    if up > viewportHeight * 0.25 || (speed > 650 && up > 24) {
                        close(upAt: max(0, speed))
                    } else {
                        onLiftCancelled(speed)
                    }
                }))
            .hoverEffect(.lift)
            // Esc closes the book on a hardware keyboard.
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(Copy.closeTheBook)

            Button { showChapters = true } label: {
                HStack(spacing: 8) {
                    Text(book?.chapterHeading(currentChapter) ?? "")
                        .font(RibbonType.displayMedium(18))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .contentTransition(.opacity)
                        .animation(RibbonMotion.settle, value: currentChapter)
                    Image(systemName: "chevron.up").font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Palette.text)
                .frame(maxWidth: .infinity, minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(Copy.chapters)

            readAloud
        }
        .padding(.horizontal, 6)
        .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.group, style: .continuous))
        .frame(maxWidth: 400)
        .padding(.horizontal, PageInk.margin)
    }

    /// The foot of the page while something is selected (A62): the toolbar,
    /// following the selection as the handles move. A view of its own, so a
    /// handle crossing a word re-reads this and nothing else.
    private struct SelectionChrome: View {
        let selection: PageSelection
        let room: Room
        var originalContext: (Int) -> OriginalContext
        var onHighlight: (VerseRange, Int, Ink) -> Void
        var onWrite: (VerseAddress) -> Void
        var onSpeak: (VerseAddress) -> Void
        var onOriginal: (OriginalSelection.WordID?) -> Void
        var onWholeVerses: (VerseRange, Int) -> Void
        var onLay: ((VerseAddress) -> Void)?

        var body: some View {
            if let range = selection.range, let chapter = selection.chapter {
                let context = originalContext(chapter)
                let chosen = context.selection(range)
                // One word selected is the word held: the original opens on
                // it (A60, §7.5).
                let line = context.line(range, held: selection.held)
                let verse = VerseAddress(bookID: range.bookID, chapter: chapter, verse: range.startVerse)
                LeaveToolbar(
                    room: room,
                    range: range,
                    roomPaused: room.isPaused,
                    onHighlight: { ink in onHighlight(range, chapter, ink) },
                    onWrite: { onWrite(verse) },
                    onSpeak: { onSpeak(verse) },
                    originalVerb: chosen.map { $0.language.rawValue.capitalized },
                    onOriginal: { onOriginal(line?.opens) },
                    // Only while an end is partial: whole verses need no
                    // widening.
                    wholeVerseVerb: range.isWholeVerses
                        ? nil : Copy.wholeVerse,
                    onWholeVerse: { onWholeVerses(range, chapter) },
                    onLay: onLay.map { lay in { lay(verse) } })
                .padding(.bottom, 14)
            }
        }
    }

    // MARK: The finishing sequence (§6.5)

    @ViewBuilder
    private var finishingSection: some View {
        // The one place that gets to feel like an event — and it still has
        // no confetti, no badge, and no number.
        VStack(spacing: 18) {
            Spacer().frame(height: 70)
            EditionCopyright(text: chapterContent(book?.chapterCount ?? 1)?.copyright)
            FireBecomesEmber(
                scale: reading.handiwork.scale, coalDepth: reading.handiwork.coalDepth,
                shape: EmberView.shape(of: reading.id),
                jar: keptForJar,
                begin: shelving != nil,
                // `reading` is the book as it was opened: finished then
                // means it has already been through this once.
                alreadyAnEmber: reading.isFinished,
                onSettled: { if let shelving { leave(shelving) } })
            VStack(spacing: 18) {
                Text(book?.name ?? "")
                    .font(RibbonType.display(30))
                    .foregroundStyle(Palette.text)
                QuietLine(
                    RibbonClock.emberRange(start: reading.startedAt, end: reading.finishedAt ?? Date()))
            }
            // The room's jar comes up where these were, as the ember forms.
            .opacity(shelving == nil ? 1 : 0)
            .animation(RibbonMotion.settle.delay(1.7), value: shelving == nil)
            VStack(spacing: 16) {
                // Either one puts the book on the shelf, and closes it once
                // the fire has become an ember; closing ends a follow.
                WayInButton(title: Copy.putItOnTheShelf) { askToShelve(.shelf) }
                QuietControl(title: Copy.startAnother) { askToShelve(.another) }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.top, 16)
            // Taken: they go while the fire settles, and cannot be taken
            // twice.
            .opacity(shelving == nil ? 1 : 0)
            .allowsHitTesting(shelving == nil)
            .animation(RibbonMotion.arrive, value: shelving == nil)
            Spacer().frame(height: 80)
        }
    }

    /// The book is finished by being put on the shelf (I46, amending §6.5's
    /// "finishing means reaching the end"). Reaching the end used to finish
    /// it for the whole room — a fling past the last verse was enough — and
    /// the fire burned down on its own while the reader was still arriving.
    /// Now the end waits with its fire lit until somebody puts the book away.
    /// The question first (I47: *"add them with a comfermation"*): putting
    /// a book on the shelf finishes it for everyone, and a stray tap at the
    /// end of a book should not. A book already an ember is not asked about.
    private func askToShelve(_ then: Shelving) {
        guard shelving == nil else { return }
        guard !reading.isFinished else {
            putOnTheShelf(then)
            return
        }
        let book = Bible.book(id: reading.bookID)?.name ?? reading.bookID
        shelvingQuestion = ConfirmState(question: Copy.putOnTheShelfQuestion(book), choices: [
            ConfirmChoice(Copy.putItOnTheShelf) { putOnTheShelf(then) },
        ])
    }

    private func putOnTheShelf(_ then: Shelving) {
        guard shelving == nil else { return }
        endFollow(telling: false)
        guard !reading.isFinished else {
            // Already an ember: there is nothing left to become.
            leave(then)
            return
        }
        // What the room's jar holds before this one goes in.
        keptForJar = model.shelf(of: room).filter { $0.id != reading.id }.map(JarEmber.init)
        shelving = then
        model.finishReading(reading)
    }

    private func leave(_ how: Shelving) {
        switch how {
        case .shelf: onFinished()
        case .another: onStartAnother()
        }
    }

    // MARK: Selection (A62)

    /// A page's selection changed: the system's, under a finger, or one
    /// the page was asked to make. Said for every word a handle crosses, so
    /// it touches the selection — which only the toolbar reads — and the
    /// composer only the first time.
    private func selectionChanged(_ ends: PageEnds?, held: Int?, chapter: Int) {
        guard let ends else {
            // A page letting go. Another chapter's selection is not this
            // page's to end, and a composer that has taken the focus keeps
            // its verse though the page has let go of it.
            guard selection.chapter == chapter, selection.range != nil else { return }
            if composer?.followsSelection == false { return }
            clearSelection(touchingThePage: false)
            return
        }
        let range = verseRange(ends, chapter: chapter)
        let before = selection.chapter
        if selection.range != range { selection.range = range }
        if selection.chapter != chapter { selection.chapter = chapter }
        if selection.held != held { selection.held = held }
        letGoOfOtherPage(before, now: chapter)
        // The toolbar and the panel follow it. Anything else gives way to
        // the toolbar, as a hold always took over from a composer.
        if composer?.followsSelection != true {
            editingNote = nil
            withAnimation(RibbonMotion.arrive) {
                heldVerse = nil
                composer = .toolbar
            }
        }
    }

    /// A stretch selected for you — a verse's number tapped, the toolbar's
    /// "the verse", VoiceOver's "leave something here" or "the original
    /// words". Said here at once, because VoiceOver has no finger on the
    /// page, and drawn by the page, which then says it back.
    private func select(_ ends: PageEnds, chapter: Int, opening: ComposerState = .toolbar) {
        let before = selection.chapter
        selection.range = verseRange(ends, chapter: chapter)
        selection.chapter = chapter
        selection.held = nil
        letGoOfOtherPage(before, now: chapter)
        editingNote = nil
        withAnimation(RibbonMotion.arrive) {
            heldVerse = nil
            composer = opening
        }
        pages[chapter]?.select(ends)
    }

    /// One selection on the screen: a chapter that held it lets go when the
    /// next is made in another. Said after the selection has moved, so that
    /// page's letting go is not taken for this one's.
    private func letGoOfOtherPage(_ before: Int?, now chapter: Int) {
        guard let before, before != chapter else { return }
        pages[before]?.clearSelection()
    }

    /// Nothing selected and nothing composing: the toolbar, the panel or
    /// the composer goes, and the page lets go of what it held — unless it
    /// is the page that let go, and is telling us.
    private func clearSelection(touchingThePage: Bool = true) {
        let chapter = selection.chapter
        selection.range = nil
        selection.chapter = nil
        selection.held = nil
        withAnimation(RibbonMotion.arrive) {
            heldVerse = nil
            composer = nil
        }
        if touchingThePage, let chapter { pages[chapter]?.clearSelection() }
    }

    /// A highlight, made of whole words — whatever part of one a handle was
    /// let go on — with the original words under them (A60): a mark is
    /// never changed once made, so this is the only moment they can be.
    private func highlight(_ range: VerseRange, chapter: Int, ink: Ink) {
        let ends = pages[chapter]?.outwardToWords(PageEnds(range)) ?? PageEnds(range)
        let anchored = OriginalWords.anchored(
            verseRange(ends, chapter: chapter), links: wordLinks(chapter: chapter), source: model.original.source)
        let made = model.addHighlight(anchored, ink: ink, in: reading)
        justMarked = made?.id
        clearSelection()
    }

    /// A stretch of this page as a mark is made of it. The offsets are this
    /// version's, and said to be; whole verses carry none.
    private func verseRange(_ ends: PageEnds, chapter: Int) -> VerseRange {
        VerseRange(
            bookID: reading.bookID, chapter: chapter,
            startVerse: ends.startVerse, endVerse: ends.endVerse,
            startChar: ends.startChar, endChar: ends.endChar,
            charTranslation: ends.isWholeVerses ? nil : translation)
    }

    // MARK: Intents

    /// VoiceOver's way to the original words (A60, §7.3): the verse selected
    /// and the panel open, in one action. A verse with no original words —
    /// one the earliest manuscripts lack — is selected, with the toolbar.
    private func openOriginal(chapter: Int, verse: Int) {
        let range = VerseRange(bookID: reading.bookID, chapter: chapter, startVerse: verse, endVerse: verse)
        select(.whole(verse), chapter: chapter)
        showOriginal(range, chapter: chapter)
    }

    /// The selection's own words, on a page of their own. The verse is
    /// still held when the page is closed, with everything there is to do
    /// with it.
    private func showOriginal(_ range: VerseRange, chapter: Int, word: OriginalSelection.WordID? = nil) {
        guard let chosen = originalContext(chapter: chapter).selection(range) else { return }
        let page = chapterContent(chapter)
        original = OriginalShown(
            selection: chosen, texts: page?.ownTexts() ?? [:], breaks: page?.ownSpanBreaks() ?? [:], opening: word)
    }

    /// The same word, elsewhere in this book, and what your version says
    /// for it there: the next few after this verse, then round to the
    /// front.
    private func alsoSaid(_ strongs: String, besides here: VerseAddress) -> [SameWord] {
        guard let whole = model.original.original(reading.bookID) else { return [] }
        var places: [(chapter: Int, verse: Int, index: Int)] = []
        for chapter in whole.chapters {
            for verse in chapter.verses where chapter.n != here.chapter || verse.v != here.verse {
                if let index = verse.words.firstIndex(where: { $0.strongs == strongs }) {
                    places.append((chapter: chapter.n, verse: verse.v, index: index))
                }
            }
        }
        let after = places.firstIndex { ($0.chapter, $0.verse) > (here.chapter, here.verse) } ?? 0
        var found: [SameWord] = []
        for place in (places[after...] + places[..<after]).prefix(8) {
            guard let said = originalContext(chapter: place.chapter).rendering(of: place.index, verse: place.verse)
            else { continue }
            found.append(SameWord(
                at: VerseAddress(bookID: reading.bookID, chapter: place.chapter, verse: place.verse), said: said))
            if found.count == 3 { break }
        }
        return found
    }

    private func tapVerse(chapter: Int, verse: Int) {
        // Tapping the text: dismiss the toolbar first; then notes; then a
        // highlight's label.
        if composer != nil || selection.range != nil {
            clearSelection()
            return
        }
        let address = VerseAddress(bookID: reading.bookID, chapter: chapter, verse: verse)
        let stack = model.notes(in: reading, chapter: chapter).filter { $0.verse.verse == verse }
        if !stack.isEmpty {
            toggleNote(at: address)
            return
        }
        if let highlight = model.highlights(in: reading, chapter: chapter).first(where: { $0.range.verses.contains(verse) }) {
            marked = .mark(highlight)
        }
    }

    /// A verse's number tapped: the whole verse, selected (A62) — the other
    /// way to it, beside the toolbar's "the verse". Something already up is
    /// dismissed first, as by any tap in the text.
    private func tapVerseNumber(chapter: Int, verse: Int) {
        if composer != nil || selection.range != nil {
            clearSelection()
            return
        }
        select(.whole(verse), chapter: chapter)
    }

    private func toggleNote(at address: VerseAddress) {
        // A selection goes first: the carve would move the words out from
        // under the system's highlight while it is drawn where they were.
        if selection.range != nil { clearSelection() }
        followState.noteMovedAt = Date()
        withAnimation(RibbonMotion.settle) {
            if openNoteVerse == address {
                closeNote()
            } else {
                // Stale geometry from the last open note would place this
                // one wrong for a frame.
                noteSlotY[address.chapter] = nil
                openNoteVerse = address
                var foundOne = false
                for note in model.notes(in: reading, chapter: address.chapter)
                where note.verse.verse == address.verse {
                    if note.authorID != model.me?.id { foundOne = true }
                    model.markFound(note)
                }
                if foundOne { considerAsking() }
            }
        }
    }

    private func closeNote() {
        followState.noteMovedAt = Date()
        withAnimation(RibbonMotion.settle) {
            openNoteVerse = nil
            noteSlotY = [:]
        }
    }

    private func follow(_ person: PresentPerson) {
        // The portrait of the person you already follow: this is the way to
        // stop (the web's "F: Follow, or stop following"). The way back to
        // where you were stays where it was.
        if model.followingPersonID == person.id {
            endFollow()
            return
        }
        // In another of the room's books: a follow from this page could only
        // wait for them to come to it. Theirs opens, with you after them.
        if let theirs = model.reading(with: person, in: room), theirs.id != reading.id {
            endFollow(telling: false)
            keepYourPlace()
            model.followingInto = person.id
            model.pendingBook = theirs
            return
        }
        // Tap a portrait to follow — no confirmation dialog (§4.2). Where
        // you were is where the page says, not the last throttled save of
        // it; and following someone else instead keeps the place you were
        // before either.
        if model.followingPersonID == nil {
            followBackOffer = (latestAddress ?? model.myPosition(in: reading), Date().addingTimeInterval(120))
        }
        // Joining someone who is reading is reading together: the tap feeds
        // the fire once, as your own scroll would. Being carried after it
        // does not.
        recordFuel(at: latestAddress)
        model.followingPersonID = person.id
        followEpoch += 1
        followState.band = .unused
        // "Ruth is with you" is the other end of this, and it only ever
        // appears because the follow travels: without this the flag was set
        // on this phone and never left it.
        presentHere(activity: true)
    }

    /// The one way a follow ends (§4.2): your own scroll after the rubber
    /// band, a chapter chosen, going on at a passage end, a named place,
    /// closing the book, their portrait tapped again, or a scroll VoiceOver
    /// or a keyboard made for you. No dialog, no words, no haptic — you just
    /// have your own scroll back, and for two minutes from now a quiet way
    /// back to where you were before it.
    ///
    /// `telling` is false when the book is closing: leaving it is the
    /// untrack, which says this and more.
    private func endFollow(telling: Bool = true) {
        guard model.followingPersonID != nil else { return }
        model.followingPersonID = nil
        followState.band = .unused
        if let offer = followBackOffer {
            withAnimation(RibbonMotion.arrive) {
                followBackOffer = (offer.address, Date().addingTimeInterval(120))
            }
        }
        // Being carried saved nothing on the way (§4.2): where the follow
        // left you is kept now, once.
        if let latestAddress, latestAddress != model.myPosition(in: reading) {
            model.savePosition(reading: reading, address: latestAddress)
        }
        if telling { presentHere(activity: true) }
    }

    /// Where the page is, said again through the channel's budget — which
    /// sends it only if it is news.
    private func presentHere(activity: Bool) {
        guard !model.readingQuietly else { return }
        let position = latestAddress ?? model.myPosition(in: reading)
        let fraction = followState.lastFraction
        let following = model.followingPersonID
        Task {
            await model.presence.present(
                position: position, scrollFraction: fraction,
                isIdle: false, following: following, activity: activity)
        }
    }

    // MARK: Following (§4.2)

    /// Following is a thread, not a jump: "Your scroll is theirs."
    ///
    /// One loop for as long as the follow lasts, a tick every quarter of a
    /// second. Each tick gives the guess whatever their phone has said
    /// since, asks it where they are reading now, finds that place on this
    /// page — set at this phone's width and size — and lets FollowCarriage
    /// decide: hold still while they read down the screen, step when they
    /// have read on, fly when the place isn't laid out here yet. It used to
    /// carry the page only when their chapter changed, and sat you at the
    /// top of it while they read on down.
    ///
    /// Nothing the loop keeps is state the body reads. Only a move itself
    /// redraws the page, once, when there is somewhere to go.
    private func carryThePage(_ key: FollowKey) async {
        guard let person = key.person, key.open, key.active else { return }
        let run = FollowRun(person: person)
        followState.run = run
        defer {
            if followState.run === run { followState.run = nil }
        }
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, model.followingPersonID == person else { return }
            followTick(run, epoch: key.epoch)
        }
    }

    private func followTick(_ run: FollowRun, epoch: Int) {
        let now = Date()
        // Gone from the room: the follow holds, and the guess starts again
        // from whatever they say when they are back.
        guard let them = model.presentPeople.first(where: { $0.id == run.person }) else {
            run.forget(at: now)
            return
        }
        // Their phone has sent its line before and has gone quiet while
        // they are here and reading: it may have lost sight of this follow
        // — an older app dropped a person whenever one of their connections
        // left. A changed presence is what it notices, so the follow is said
        // again (A64). A current app never needs it, and a quiet follower
        // is never seen at all.
        if !model.readingQuietly, !them.isIdle, model.speaksReading(run.person),
           now.timeIntervalSince(run.startedAt) >= FollowRun.askAgainAfter,
           now.timeIntervalSince(run.askedAt ?? .distantPast) >= FollowRun.askAgainAfter {
            let line = model.heard(from: run.person).flatMap { $0.fromPresence ? nil : $0.report.received }
            if line.map({ now.timeIntervalSince($0) >= FollowRun.askAgainAfter }) ?? true {
                run.askedAt = now
                Task { await model.presence.askAgain() }
            }
        }
        let chapterCount = book?.chapterCount ?? 1
        if let heard = model.heard(from: run.person), run.takes(heard) {
            run.fed = heard.report.received
            if heard.book == reading.bookID {
                var report = onThisPage(heard)
                // The same line again — their phone saying it every so
                // often while they read down a still screen — is set where
                // it was set the first time. It can come out somewhere else
                // now: heard before this page held their chapter, it kept
                // the share of the verse they said; their words, once the
                // chapter is here, put it a few words on. Given as it now
                // comes out, a line that has not moved was a move, and
                // taught the guess a scroll of a few words.
                if report.settled, let last = run.heardLine, last.page == translation,
                   last.word == heard.word, PagePoint.same(heard.report.at, last.at) {
                    report.at = last.onThisPage
                } else {
                    run.heardLine = (at: heard.report.at, word: heard.word, page: translation, onThisPage: report.at)
                }
                feed(report, fromPresence: heard.fromPresence, to: run, chapterCount: chapterCount)
            }
        } else if run.fed == nil, now.timeIntervalSince(run.startedAt) >= FollowRun.waitForTheirLine,
                  let there = them.position, there.bookID == reading.bookID {
            // Nothing yet this run can take. A line kept from well before it
            // began is where they were — an earlier follow's, from a phone
            // that stopped sending when it ended — so the page has waited a
            // moment for the one their phone sends on seeing you follow. It
            // has not come: their presence, where it says they are now,
            // will do until it does. Marked as taken from when the follow
            // began, so a line already on its way is still taken.
            run.fed = run.startedAt
            let report = ReadingReport(
                at: ReadingPoint(chapter: there.chapter, verse: there.verse), settled: true, received: now)
            feed(report, fromPresence: true, to: run, chapterCount: chapterCount)
        }
        // In another book, as far as their presence says: held.
        if let there = them.position, there.bookID != reading.bookID { return }
        guard let reported = run.estimate.reported else { return }
        let rulers = run.measure(around: reported.chapter, count: chapterCount, text: { chapterContent($0) })
        // "Here, but still": the guess stops where it is.
        if them.isIdle { run.estimate.hold(at: now, rulers: { rulers[$0] }) }
        guard let guess = run.estimate.point(at: now, rulers: { rulers[$0] }),
              !pageIsBusy(run, now: now)
        else { return }

        let viewport = viewportHeight
        let y = screenY(of: guess)
        if let stuckAt = run.stuckAt {
            guard let y, abs(y - stuckAt) >= viewport * 0.1 else { return }
            run.stuckAt = nil
        }
        // What their phone actually said, which no step lifts off the top
        // of the screen — unless it came from presence, which is always a
        // scroll behind.
        let reportedY = run.fromPresence ? nil : screenY(of: reported)
        // A guess run on into the chapter after their line moves the page
        // only once their line can be measured here: with that chapter still
        // being set, nothing would hold a step back, and the next chapter's
        // head came up while they were still at the end of this one.
        if !run.fromPresence, y != nil, reportedY == nil, guess.chapter != reported.chapter { return }
        let manner: FollowCarriage.Manner = UIAccessibility.isVoiceOverRunning
            ? .spoken
            : (UIAccessibility.isReduceMotionEnabled ? .calm : .moving)
        if manner != .spoken { run.spokenTo = nil }
        // Once the guess is on this screen at or below the top line, their
        // going back is answered: the page shows it. Left standing, it was
        // taken for a new one whenever their line dipped under the top,
        // minutes later (A64).
        if let y, Double(y) >= FollowCarriage.topLine * Double(viewport), run.estimate.wentBackAt != nil {
            run.backStepAt = now
        }
        var wentBack = false
        if let back = run.estimate.wentBackAt {
            wentBack = run.backStepAt.map { back > $0 } ?? true
        }
        let move = FollowCarriage.move(
            y: y.map { Double($0) }, reported: reportedY.map { Double($0) },
            viewport: Double(viewport), minStep: Double(viewport * 0.06),
            realign: followState.realignedEpoch != epoch, wentBack: wentBack, manner: manner)
        // The first move of a follow may bring the guess to the line from
        // inside the band; that first decision is the move, even when it is
        // to stay — or a hair's drift later would be a one-point step.
        switch move {
        case .hold:
            followState.realignedEpoch = epoch
            return
        case .step(let distance):
            followState.realignedEpoch = epoch
            if distance < 0 { run.backStepAt = now }
            if manner == .spoken {
                // A screen reader moves only when their line has left the
                // screen, and then as a landing on the verse their phone
                // said — not on a guess — which reads itself out.
                speakTo(reported, run: run, now: now)
            } else {
                // A guess this page hasn't set out yet steps too, as far
                // as their own line on screen allows.
                stepPage(by: CGFloat(distance), guessAt: y, run: run, calm: manner == .calm)
            }
        case .fly:
            // Where a flight goes: the guess — or the place their phone
            // said, read aloud, and whenever the guess has run on into
            // another chapter. Sent to the next chapter's first words, the
            // page opened that chapter at its head while they were still
            // reading the end of this one.
            let target = manner == .spoken || guess.chapter != reported.chapter ? reported : guess
            // Their line is set out on this page, only off the screen: a step
            // brings it to the landing line, part and all. A landing aims at
            // its verse's first line, and with their line at the foot of a
            // verse taller than the screen that brought the first line back
            // every tick and never their line. A chapter a flight could not
            // reach is reached this way too, once it is set.
            if manner != .spoken, let there = screenY(of: target) {
                followState.realignedEpoch = epoch
                let distance = there - CGFloat(FollowCarriage.landingLine) * viewport
                guard abs(distance) >= 1 else { return }
                if distance < 0 { run.backStepAt = now }
                stepPage(by: distance, guessAt: y, run: run, calm: manner == .calm)
                return
            }
            // A flight barred until they say something new decides nothing:
            // the first decision is still to come when that chapter is set.
            guard run.noFlyTo != target.chapter else { return }
            followState.realignedEpoch = epoch
            if manner == .spoken {
                speakTo(target, run: run, now: now)
            } else {
                flyTo(target, run: run, now: now, speaking: false)
            }
        }
    }

    /// What their phone said, set in this page's version (A60). When they
    /// read another version and said which original word was under their
    /// line, the line goes to where this version says that word; otherwise
    /// — the same version, an older build, a verse with no links here — it
    /// is the share of the verse they said, as it always was. Nothing else
    /// in the guess changes: their pace is still learned in these words.
    private func onThisPage(_ heard: HeardReading) -> ReadingReport {
        // The common case, one version or a build that says nothing finer,
        // asks for no links at all.
        guard heard.word != nil, let from = heard.translation, from != translation else { return heard.report }
        var report = heard.report
        let at = report.at
        report.at = OriginalWords.carried(
            at, word: heard.word, wordsSource: heard.wordsSource,
            from: from, to: translation, source: model.original.source,
            links: wordLinks(chapter: at.chapter)?[at.verse],
            text: chapterContent(at.chapter)?.ownText(verse: at.verse))
        return report
    }

    /// A word from their phone, given to the guess. Their own line, after
    /// only their presence, starts the guess afresh: a verse's first line,
    /// always a scroll behind, is no rest to learn a pace or a scroll from.
    /// And the page meets it once, from wherever presence left it: a
    /// rationed roster's verse can be half a screen from their line, and
    /// inside the band nothing would ever correct that.
    private func feed(_ report: ReadingReport, fromPresence: Bool, to run: FollowRun, chapterCount: Int) {
        if !fromPresence {
            if !run.heardTheirLine, run.estimate.reported != nil {
                run.estimate = ReadingEstimate()
                followState.realignedEpoch = nil
            }
            run.heardTheirLine = true
        }
        let news = !report.settled || !PagePoint.same(report.at, run.estimate.reported)
        let measured = run.measure(around: report.at.chapter, count: chapterCount, text: { chapterContent($0) })
        run.estimate.observe(report, rulers: { measured[$0] })
        run.fromPresence = fromPresence
        if news {
            run.stuckAt = nil
            run.noFlyTo = nil
            run.spokenTo = nil
        }
    }

    /// Under VoiceOver, a landing on the verse their phone said. The same
    /// verse is not landed on again until they say something new: a verse
    /// taller than the screen never brings their line onto it, and landing
    /// there again every tick pulled the voice back to the verse's start
    /// four times a second.
    private func speakTo(_ point: ReadingPoint, run: FollowRun, now: Date) {
        if let last = run.spokenTo, last.chapter == point.chapter, last.verse == point.verse { return }
        run.spokenTo = (chapter: point.chapter, verse: point.verse)
        flyTo(point, run: run, now: now, speaking: true)
    }

    /// Everything that keeps the page still for now, whatever the guess
    /// says: a finger on it, a scroll or a move of ours under way, the
    /// rubber band, and anything the reader is doing on the page — a verse
    /// selected, the toolbar, a composer or the original words up, a note
    /// open or unfurling, the chapter list, the presence panel, a
    /// highlight's label, the book closing. The page never moves out from
    /// under what you are doing.
    private func pageIsBusy(_ run: FollowRun, now: Date) -> Bool {
        let state = followState
        if let landing, !landing.arrived {
            // A flight that has not arrived in three seconds is not going
            // to — a chapter that would not come, or was never downloaded.
            // It lets go, and that chapter is not tried again until they
            // say something new. Timed from when this loop first saw it if
            // the loop did not send it: one started before a restart, or
            // the page's own opening landing, stuck when the follow began —
            // or nothing would ever let go of it.
            let chapter = landing.address.chapter
            if run.flying?.chapter != chapter { run.flying = (chapter: chapter, since: now, began: now) }
            // A chapter whose words are still coming — a licensed version,
            // streamed — has not failed to come: its three seconds start
            // once they are here. A quarter of a minute in all, and it is
            // given up on all the same.
            if chapterContent(chapter) == nil, !chapterFailed.contains(chapter) {
                run.flying?.since = now
            }
            if let flying = run.flying,
               now.timeIntervalSince(flying.since) > 3 || now.timeIntervalSince(flying.began) > 15 {
                endLanding()
                // Barred only when the chapter would not come, or the page
                // reached it and still could not land. A streamed chapter
                // pushed off the page by the one above it getting its words
                // was never reached: it is flown to again, now that the
                // page around it has its real height (I40).
                if chapterFailed.contains(flying.chapter)
                    || (chaptersOnPage.contains(flying.chapter) && chapterLayouts[flying.chapter] != nil) {
                    run.noFlyTo = flying.chapter
                }
                run.flying = nil
                // It left the page at the head of that chapter, which is no
                // place to hold: once the chapter is set, the first move
                // brings the guess to the landing line from wherever it is —
                // and under VoiceOver lands on their verse, which was never
                // reached, so is not one it has already spoken.
                followState.realignedEpoch = nil
                if run.spokenTo?.chapter == flying.chapter { run.spokenTo = nil }
            }
            return true
        }
        run.flying = nil
        return fingerDown || state.phase != .idle || now < state.movingUntil
            || state.bandInPlay || !state.viewportMeasured || closing
            || selection.range != nil || composer != nil || openNoteVerse != nil
            || now.timeIntervalSince(state.noteMovedAt) < RibbonMotion.settleDuration + 0.1
            || showChapters || state.panelOpen || marked != nil
    }

    /// Where a point is on this screen, from the viewport's top — only if
    /// its chapter is built and typeset here, and nil otherwise, which is a
    /// flight rather than a step aimed at a chapter that isn't there.
    private func screenY(of point: ReadingPoint) -> CGFloat? {
        guard chaptersOnPage.contains(point.chapter),
              let layout = chapterLayouts[point.chapter],
              let frame = chapterFrames[point.chapter],
              let y = PagePoint.y(of: point, in: layout)
        else { return nil }
        return frame.minY + y
    }

    /// A step: the whole page moved on by `distance`, the way they move
    /// their own. The mark is a point in a chapter, not a view: the move is
    /// made on the next turn of the main queue by the distance the page then
    /// measures from it to the top of the screen (I40).
    private func stepPage(by distance: CGFloat, guessAt y: CGFloat?, run: FollowRun, calm: Bool) {
        // Put at the top of the screen — where `.top` really puts a view,
        // as the landing does — the mark leaves the page exactly `distance`
        // on from where it rests: measured from the chapter the screen's
        // top is in, not the guess's, and never held inside that chapter.
        // Held to the top of the guess's chapter, a step into the next one
        // brought its head all the way up, past their passage end and past
        // the line their phone had said.
        guard let rest = restingPlace(), let frame = chapterFrames[rest.chapter] else { return }
        followMark = FollowPlace(chapter: rest.chapter, y: rest.y + distance)
        run.step = (chapter: rest.chapter, top: frame.minY, guess: y)
        followState.movingUntil = Date().addingTimeInterval(3)
        let step = followState.nextStep(calm ? .fade : .ease)
        DispatchQueue.main.async { followStep = step }
    }

    /// The follow's move, made on the scroll view itself by the distance
    /// its mark is from the top of the screen (I40).
    private func take(_ step: FollowStep) {
        switch step.way {
        case .ease:
            pageScroller.move(by: distanceToTop(of: followMark) ?? 0, duration: RibbonMotion.settleDuration) {
                followStepped()
            }
        case .fade:
            // Reduce motion: the text lets go, is there, and comes back — a
            // fade, which §11 turns movement into, and not a cut, which it
            // does not. Opacity, so the plain tokens.
            //
            // The jump comes a fade after the step was asked for, and the
            // page may no longer be the follow's by then: a finger came
            // down, the rubber band took it, "continue" ended the follow and
            // went on. Then it stays where the reader has it, and only the
            // text comes back.
            withAnimation(RibbonMotion.release) {
                pageOpacity = 0
            } completion: {
                let still = model.followingPersonID != nil && followState.phase == .idle
                    && !followState.bandInPlay && !fingerDown && !closing
                if still { pageScroller.move(by: distanceToTop(of: followMark) ?? 0, duration: 0) {} }
                withAnimation(RibbonMotion.arrive) {
                    pageOpacity = 1
                } completion: {
                    followStepped(made: still)
                }
            }
        case .back:
            // The rubber band letting go: whatever the fling was still
            // doing, the page goes back where it was resting, on `release`
            // — a gesture let go of halfway, back where it was — and under
            // reduce motion it is simply back.
            let duration = reduceMotion ? 0 : RibbonMotion.releaseDuration
            pageScroller.move(by: distanceToTop(of: followMark) ?? 0, duration: duration) {
                bandReturned()
            }
        }
    }

    /// A step has come to rest. One that moved the page by less than a
    /// point — the foot of the book, a page that would not go — is not
    /// asked for again until the guess has moved on or they have said
    /// something new. A step that was never made (`made` false: the page
    /// was the reader's again by the time it could be) says nothing about
    /// whether the page would go.
    private func followStepped(made: Bool = true) {
        followState.movingUntil = Date().addingTimeInterval(0.15)
        guard let run = followState.run, let step = run.step else { return }
        run.step = nil
        guard made else { return }
        if let top = chapterFrames[step.chapter]?.minY, abs(top - step.top) >= 1 { return }
        run.stuckAt = step.guess ?? .infinity
    }

    /// A flight of the follow's own. The landing's page-fly, without its
    /// keeping of your place: being sent after someone is not your own
    /// going somewhere. Under reduce motion it is simply there (I22).
    private func flyTo(_ point: ReadingPoint, run: FollowRun, now: Date, speaking: Bool) {
        run.flying = (chapter: point.chapter, since: now, began: now)
        fetchAhead(of: point.chapter)
        land(
            at: VerseAddress(bookID: reading.bookID, chapter: point.chapter, verse: point.verse),
            animated: true, keepingYourPlace: false, speaking: speaking)
    }

    /// A streamed version's chapter a flight is going to, and the one above
    /// it, fetched by the flight rather than by their placeholders (I40). A
    /// placeholder's fetch is cancelled when the lazy stack lets it go — and
    /// the chapter above a landing getting its words pushes the landing's
    /// own off the page, and its fetch with it. Fetched here, both arrive
    /// whatever the stack does, and the page around the verse has its real
    /// height before the flight's second move.
    private func fetchAhead(of chapter: Int) {
        guard let licensed = TranslationRegistry.translation(for: translation), !licensed.isBundled else { return }
        for n in [chapter, chapter - 1] where n >= 1 && chapterContent(n) == nil && !chapterFailed.contains(n) {
            Task {
                let address = VerseAddress(bookID: reading.bookID, chapter: n, verse: 1)
                guard let fetched = await model.scripture.ensureRemoteChapter(address, translation: licensed) else { return }
                withAnimation(RibbonMotion.arrive) {
                    remoteChapters[RemoteChapter(translation: licensed.id, chapter: n)] = fetched
                    // Its placeholder's own fetch may have failed first:
                    // the chapter came, and is not one that would not.
                    chapterFailed.remove(n)
                }
            }
        }
    }

    // MARK: The rubber band

    /// A drag began while following. The first one of a follow is the
    /// rubber band (§4.2: "a gentle rubber-band on the first gesture so it
    /// never happens by accident"): it scrolls, and on letting go the page
    /// goes back where it was resting. Any later one — one that starts
    /// while the band is still going back included — ends the follow at
    /// its first movement, and the scroll is all yours. With nothing to go
    /// back to, the first one ends it.
    ///
    /// SwiftUI gives a scroll view no way to resist a finger, so the band
    /// scrolls freely under it and resists only by returning.
    private func gestureBegan() {
        let touched = followState.restAtTouch
        followState.restAtTouch = nil
        guard model.followingPersonID != nil else { return }
        // Each following the other, the two pages wait on one another. The
        // first to scroll leads, at once, and the other goes with them (A81).
        guard followState.band == .unused, followedIsHere, !followedIsWithMe, let rest = touched ?? restingPlace() else {
            endFollow()
            return
        }
        followState.band = .held(rest: rest)
        // The band's own drag is you, and counts as being here.
        presentHere(activity: true)
    }

    /// The finger has let go of the band: back at once, whatever the fling
    /// had in mind.
    private func gestureEnded() {
        guard case .held(let rest) = followState.band else { return }
        followState.band = .returning
        followMark = rest
        followState.movingUntil = Date().addingTimeInterval(3)
        let step = followState.nextStep(.back)
        DispatchQueue.main.async { followStep = step }
    }

    private func bandReturned() {
        followState.movingUntil = Date().addingTimeInterval(0.15)
        if followState.band == .returning { followState.band = .spent }
    }

    /// The person you follow is following you.
    private var followedIsWithMe: Bool {
        model.presentPeople.first { $0.id == model.followingPersonID }.map { model.isWithMe($0) } ?? false
    }

    /// The person you follow is in the room and in this book.
    private var followedIsHere: Bool {
        guard let id = model.followingPersonID,
              let them = model.presentPeople.first(where: { $0.id == id })
        else { return false }
        return them.position.map { $0.bookID == reading.bookID } ?? true
    }

    /// Where the page rests now, as a mark would find it again: the last
    /// chapter on the page whose top is at or above the top of the screen,
    /// and how far below its top the screen's is. That can be past the
    /// chapter's own lines — in the passage end under it, on the card —
    /// or, with no chapter above the top (the book's top margin), above
    /// the first chapter's head. The mark goes there all the same, and is
    /// never pulled back inside the chapter: it is a point, and put at the
    /// top of the screen it leaves the page exactly where it was, where a
    /// mark held to the chapter would bring the next chapter's head up.
    private func restingPlace() -> FollowPlace? {
        let top = scrollTop ?? topInset
        var rest: FollowPlace?
        for n in chaptersOnPage.sorted() {
            guard let frame = chapterFrames[n] else { continue }
            if frame.minY <= top || rest == nil {
                rest = FollowPlace(chapter: n, y: top - frame.minY)
            }
            if frame.minY > top { break }
        }
        return rest
    }

    /// How far the page has to move to put a point of a chapter — a mark's
    /// place, in the chapter's own space — where `.top` puts a view: the
    /// distance the scroll view is moved by (I40). Nil when that chapter is
    /// not on the page, and there is nothing to measure it against.
    private func distanceToTop(of place: FollowPlace?) -> CGFloat? {
        guard let place, let frame = chapterFrames[place.chapter] else { return nil }
        return frame.minY + place.y - (scrollTop ?? topInset)
    }

    private func landingDistance(_ mark: (chapter: Int, y: CGFloat)?) -> CGFloat? {
        distanceToTop(of: mark.map { FollowPlace(chapter: $0.chapter, y: $0.y) })
    }

    /// A scroll nobody accounts for — not a finger's, not its momentum,
    /// not a move of ours — is still yours: VoiceOver's three-finger
    /// scroll, a keyboard's, a trackpad's. More than a quarter of a screen
    /// of it ends a follow, with no rubber band, because nobody does it by
    /// accident. A page laid out again does not move the offset, so a note
    /// opening or a chapter arriving is not taken for one.
    private func watchForOwnScroll(_ offset: CGFloat) {
        let state = followState
        let accounted = state.phase == .interacting || state.phase == .decelerating
            || state.phase == .tracking || Date() < state.movingUntil
            || (landing.map { !$0.arrived } ?? false)
        guard model.followingPersonID != nil, !accounted, let quiet = state.quietOffset else {
            state.quietOffset = offset
            return
        }
        if abs(offset - quiet) > viewportHeight * 0.25 {
            state.quietOffset = offset
            endFollow()
        }
    }

    // MARK: Being followed (§4.2)

    /// Where this page's reading line is, in the words both phones share,
    /// for whoever follows you: the point at the upper third, and the last
    /// thing you can actually see — above the home indicator and whatever
    /// the bottom chrome is covering. Measured from the page every time,
    /// never taken from where a landing is holding it. The channel keeps
    /// it and sends it only while somebody present follows you.
    private func sayWhereImReading(settled: Bool) {
        guard followState.isOpen, !model.readingQuietly, !closing, !followState.bandInPlay else { return }
        let line = viewportHeight * 0.3
        guard let at = pagePoint(at: line) else { return }
        let bottom = viewportHeight - followState.bottomInset - followState.chromeHeight
        var seen = pagePoint(at: max(line, bottom))
        // Never two chapters on: a short chapter wholly on screen ends
        // where the next one does.
        if let last = seen, last.chapter > at.chapter + 1 {
            seen = chapterLayouts[at.chapter + 1].flatMap { PagePoint.end(of: at.chapter + 1, in: $0) }
        }
        let end = seen
        let book = reading.bookID
        let carried = model.followingPersonID != nil
        // The original word under the line, so a follower reading another
        // version goes to the same words rather than the same share of the
        // verse (A60). The part is a share of the verse's height, taken as
        // the same share of its text: near enough to find the word.
        let version = translation
        let source = model.original.source
        var under: Int?
        if source != nil,
           let text = chapterContent(at.chapter)?.ownText(verse: at.verse),
           let links = wordLinks(chapter: at.chapter)?[at.verse] {
            under = OriginalWords.word(at: at.part, text: text, links: links)
        }
        // A position means nothing without the numbering it counts in, so
        // the two go together or not at all.
        let word = under
        let wordsSource = under == nil ? nil : source
        Task {
            await model.presence.sendReading(
                book: book, at: at, end: end, settled: settled, carried: carried,
                translation: version, word: word, wordsSource: wordsSource)
        }
    }

    /// A line at this height on the screen, as a point. Over a passage end
    /// or a card it is the chapter above, read to its end; over the
    /// finishing, the last chapter's.
    private func pagePoint(at line: CGFloat) -> ReadingPoint? {
        var above: (chapter: Int, layout: ChapterLayout)?
        for n in chaptersOnPage.sorted() {
            guard let frame = chapterFrames[n], let layout = chapterLayouts[n] else { continue }
            if line < frame.minY { break }
            if line < frame.maxY { return PagePoint.at(line - frame.minY, chapter: n, in: layout) }
            above = (chapter: n, layout: layout)
        }
        guard let above else { return nil }
        return PagePoint.end(of: above.chapter, in: above.layout)
    }

    /// Mid-scroll, once a second at most, while somebody follows you.
    private func sayWhileScrolling() {
        let state = followState
        guard state.phase != .idle, Date().timeIntervalSince(state.lastInFlight) >= 1,
              let me = model.me?.id,
              model.presentPeople.contains(where: { $0.followingPersonID == me })
        else { return }
        state.lastInFlight = Date()
        sayWhereImReading(settled: false)
    }

    /// The page at rest: a moment after the last movement of the scroll or
    /// of the layout, with no finger on it and nothing under way. However
    /// it came to rest — a fling, a jump with no animation, a landing, a
    /// note opening — its resting place is said, to presence (which a
    /// throttle that only ever fires as a scroll begins had never heard)
    /// and to whoever follows.
    private func settleSoon() {
        let state = followState
        state.settleDue = Date().addingTimeInterval(0.15)
        guard state.settleTask == nil else { return }
        state.settleTask = Task {
            while let due = state.settleDue, due > Date(), !Task.isCancelled {
                try? await Task.sleep(for: .seconds(max(0, due.timeIntervalSinceNow)))
            }
            state.settleTask = nil
            state.settleDue = nil
            guard !Task.isCancelled, state.phase == .idle, !fingerDown else { return }
            // Not activity: the scroll that got here already said so.
            presentHere(activity: false)
            sayWhereImReading(settled: true)
        }
    }

    // MARK: Landing on a verse (deviation 7, I30)

    /// The verse a place is at. A card's is the head of its chapter — the
    /// address a reader there is at, which is what presence says ("Mark 6").
    private func address(of place: ReadingPlace?) -> VerseAddress {
        switch place {
        case .verse(let address)?:
            return address
        case .card(let chapter)?:
            return VerseAddress(bookID: reading.bookID, chapter: chapter, verse: 1)
        case nil:
            return model.myPosition(in: reading)
        }
    }

    /// Sends the page to a place: its card, or its verse.
    private func go(to place: ReadingPlace?, opening: Bool) {
        if case .card(let chapter)? = place {
            landOnCard(of: chapter, opening: opening)
        } else {
            land(at: address(of: place), animated: false, opening: opening)
        }
    }

    /// Sends the page to the card at the foot of a chapter (§6.4). "The
    /// cards are open" is about the card, and it sits below the chapter's
    /// last verse: landing on the chapter's head put a whole chapter between
    /// the reader and what they had been told about. The passage end comes
    /// to the top of the screen. It is not a verse, so nothing is held —
    /// your place stays your own until you read on.
    ///
    /// The last chapter has no passage end: it ends in the finishing, and a
    /// card is never set there. A card named in it lands on its chapter.
    private func landOnCard(of chapter: Int, opening: Bool) {
        guard chapter >= 1, chapter < (book?.chapterCount ?? 1) else {
            land(
                at: VerseAddress(bookID: reading.bookID, chapter: max(1, chapter), verse: 1),
                animated: false, opening: opening)
            return
        }
        keepYourPlace()
        endLanding()
        landingMove = LandingMove(target: .passageEnd(chapter), animated: false)
    }

    /// Wherever the page is now is where you were reading, and a move is
    /// about to take it somewhere else: keep it, ahead of the throttle. A
    /// page held where it was sent has not been read from, and keeps
    /// nothing.
    private func keepYourPlace() {
        if landing == nil, let latestAddress, latestAddress != model.myPosition(in: reading) {
            model.savePosition(reading: reading, address: latestAddress)
        }
    }

    /// Sends the page to a verse.
    ///
    /// The verse's first line comes to rest just above the reading line —
    /// the upper third, the line `trackReading` reads your place from — so
    /// the page, measuring itself, finds the verse it was sent to. It used
    /// to land on the top of the verse's chapter, where the same measure
    /// found a verse a screen or more earlier, and saved that: every time the
    /// book was opened and closed, your place slid back to the head of its
    /// chapter.
    ///
    /// A verse near the head of its chapter does not move the page past the
    /// head. With the chapter's top at the top of the screen it is already
    /// above the line, and the chapter opens as a chapter.
    ///
    /// Animated, the page travels one way only. A chapter that is not on the
    /// page comes in at its top when the page is travelling down to it and
    /// at its foot travelling up, and the second move, to the line, is made
    /// only if it carries on the same way. A verse it would have to turn back
    /// for is already on the screen, and turning back is the overshoot §9.1
    /// forbids.
    ///
    /// A follow's flight uses the same moves, but it is not your own going
    /// somewhere, so it keeps nothing (`keepingYourPlace: false`).
    private func land(
        at address: VerseAddress, animated: Bool, opening: Bool = false,
        keepingYourPlace: Bool = true, speaking: Bool = false
    ) {
        guard address.bookID == reading.bookID else { return }
        if keepingYourPlace { keepYourPlace() }
        let from = latestAddress ?? model.myPosition(in: reading)
        latestAddress = address
        landingMark = nil
        let chapter = address.chapter
        if opening {
            // The page starts at the top of the book: the first chapter is
            // already here, and every other one is further down.
            if chapter <= 1 {
                landing = Landing(address: address, animated: false, approach: .bookTop)
            } else {
                landing = Landing(address: address, animated: false, approach: .travelling(down: true, done: false))
                landingMove = LandingMove(target: .chapter(chapter, .top), animated: false)
            }
        } else if chaptersOnPage.contains(chapter), chapterLayouts[chapter] != nil {
            landing = Landing(address: address, animated: animated, approach: .onPage, speaks: speaking, from: from)
            continueLanding(in: chapter)
        } else {
            let down = address >= from
            landing = Landing(
                address: address, animated: animated,
                approach: .travelling(down: down, done: false), speaks: speaking, from: from,
                streamed: chapterContent(chapter) == nil)
            landingMove = LandingMove(target: .chapter(chapter, down ? .top : .bottom), animated: animated)
        }
    }

    /// The second half of a landing, once the verse's chapter is on the
    /// page and typeset: the move to the line itself — or none, when the
    /// verse is already where it should be.
    private func continueLanding(in chapter: Int) {
        guard var landing, landing.address.chapter == chapter,
              !landing.placed, !landing.arrived,
              chaptersOnPage.contains(chapter),
              let layout = chapterLayouts[chapter],
              let frame = chapterFrames[chapter]
        else { return }
        // The first time, what `.top` means on this screen.
        switch landing.approach {
        case .onPage:
            break
        case .bookTop:
            // At rest, the first chapter sits the page's top margin below
            // where `.top` would put it.
            learnScrollTop(frame.minY - Self.pageTop)
        case .travelling(let down, let done):
            guard done else { return }
            // Just put there by `.top`: this is what `.top` means — except
            // in the last chapter, which can be too short for the page to
            // scroll its top all the way up.
            if down, chapter < (book?.chapterCount ?? 1) {
                learnScrollTop(frame.minY)
            }
        }
        guard let verseY = firstLine(of: landing.address.verse, in: layout) else {
            arrive()
            return
        }
        let line = viewportHeight * 0.3 - Self.landingLead
        let top = scrollTop ?? topInset
        // Far enough into the chapter that the mark, put at the top, leaves
        // the verse's line on the reading line — but never above the
        // chapter's own top: a verse near the head of its chapter is already
        // above the line with the chapter beginning at the top of the
        // screen, and the chapter opens as a chapter.
        let markY = max(0, verseY + top - line)
        // How far the page has to travel for it: down the book is positive.
        let distance = frame.minY - top + markY
        let goes: Bool
        switch landing.approach {
        case .bookTop:
            // Opened at the very top of the book, margin and all: it moves
            // only for a verse below the line.
            goes = frame.minY + verseY - line > 1
        case .travelling(let down, _) where landing.animated && !reduceMotion && !landing.streamed:
            goes = down ? distance > 1 : distance < -1
        default:
            goes = abs(distance) > 1
        }
        guard goes else {
            arrive()
            return
        }
        landingMark = (chapter, markY)
        landing.placed = true
        self.landing = landing
        let animated = landing.animated
        // Measured again when it is made, on the next turn of the main
        // queue, against wherever the chapter is by then (I40).
        DispatchQueue.main.async {
            landingMove = LandingMove(target: .mark, animated: animated)
        }
    }

    private func landingMoved(_ move: LandingMove) {
        guard let landing else { return }
        switch move.target {
        case .chapter(let chapter, _):
            guard chapter == landing.address.chapter,
                  case .travelling(let down, false) = landing.approach
            else { return }
            self.landing?.approach = .travelling(down: down, done: true)
            continueLanding(in: chapter)
        case .mark:
            guard landing.placed, !landing.arrived else { return }
            arrive()
        case .passageEnd:
            break
        }
    }

    /// There. From here the landing is a hold, against whatever
    /// `trackReading` next finds the page at rest on.
    private func arrive() {
        landing?.arrived = true
        landing?.line = nil
        // Under VoiceOver a follow's landing hands the listener the verse it
        // came to, which reads itself — no new words. Only when it took
        // them somewhere: a landing where the page already was, on the verse
        // it was already on, leaves the voice where it is.
        if let landing, landing.speaks, landing.moved || landing.address != landing.from,
           let element = pages[landing.address.chapter]?.accessibilityElement(forVerse: landing.address.verse) {
            UIAccessibility.post(notification: .layoutChanged, argument: element)
        }
    }

    /// The page is yours again.
    private func endLanding() {
        if landing != nil { landing = nil }
        if landingMark != nil { landingMark = nil }
    }

    /// The verse the page was sent to, for as long as it is still where you
    /// are; nil, and the page is yours.
    ///
    /// Without the hold, the page's own measure would decide where you are
    /// the moment it came to rest — and that measure is only as good as the
    /// landing's aim. A line out either way, and every open would move you a
    /// verse. Held, you are where you were sent until a scroll carries the
    /// reading line off the verse it came to rest on.
    private func heldLanding(against address: VerseAddress) -> VerseAddress? {
        guard let landing else { return nil }
        guard landing.arrived else {
            // Still on its way. A finger on the page takes it back mid-flight.
            if fingerDown {
                endLanding()
                return nil
            }
            return landing.address
        }
        guard let line = landing.line else {
            self.landing?.line = address
            return landing.address
        }
        if line == address { return landing.address }
        endLanding()
        return nil
    }

    /// What a scroll to `.top` was seen to mean, kept if it is a believable
    /// answer: no higher than the scroll view's own top, and above the
    /// reading line. Learned once, normally as the book opens, and kept for
    /// as long as the page is open.
    private func learnScrollTop(_ value: CGFloat) {
        guard scrollTop == nil, value >= -1, value < viewportHeight * 0.3 - Self.landingLead else { return }
        scrollTop = value
    }

    /// A verse's first line in its chapter — or, in a version without that
    /// verse (there are verses some translations leave out), the nearest one
    /// before it that the version has.
    private func firstLine(of verse: Int, in layout: ChapterLayout) -> CGFloat? {
        if let y = layout.verseFirstLineY[verse] { return y }
        return layout.verseFirstLineY.filter { $0.key < verse }.max { $0.key < $1.key }?.value
    }

    /// `upAt`: closed by the sweep up from the Wave, going up at that
    /// speed — the page leaves by the top, not the foot.
    private func close(upAt speed: CGFloat? = nil, downAt fall: CGFloat? = nil) {
        guard !closing else { return }
        closing = true
        // Closing ends a follow. A page only ever carried by one was not
        // read past the hint, and fed nothing (§4.2: carried is not
        // reading).
        let carried = model.followingPersonID != nil
        endFollow(telling: false)
        if !carried {
            if !model.state.hasSeenMarginHint {
                model.markMarginHintSeen()
            }
            recordFuel()
        }
        // Where you stopped: the page's own last word on it, ahead of the
        // throttled save — unless the page is still held where it was sent,
        // which is not somewhere you read to (I30). Then it is your own
        // place, untouched.
        let here = landing == nil ? (latestAddress ?? model.myPosition(in: reading)) : model.myPosition(in: reading)
        if here != model.myPosition(in: reading) {
            model.savePosition(reading: reading, address: here)
        }
        // Closing the book leaves the ribbon where you were — only if you
        // moved, and never in a finished book (A30).
        if let openedAt, openedAt != here, !reading.isFinished {
            model.leaveTheRibbon(in: reading, at: here)
        }
        if let speed {
            onCloseUp(speed)
        } else if let fall {
            onCloseDown(fall)
        } else {
            onClose()
        }
    }

    private func trackReading(chapter: Int, frame: CGRect) {
        // The chapter whose top has crossed the upper third is where you
        // are.
        let threshold = viewportHeight * 0.3
        guard frame.minY < threshold, frame.maxY > threshold else { return }
        let yInChapter = threshold - frame.minY
        // The same measure the reading line is sent with: of verses that
        // begin on one line, the last.
        let verse = chapterLayouts[chapter].flatMap { PagePoint.at(yInChapter, chapter: chapter, in: $0)?.verse } ?? 1
        let measured = VerseAddress(bookID: reading.bookID, chapter: chapter, verse: verse)
        // A verse the page was sent to stays where you are until you move
        // off it (I30).
        let held = heldLanding(against: measured)
        let address = held ?? measured
        latestAddress = address
        if headChapter != address.chapter { headChapter = address.chapter }
        let fraction = max(0, min(1, Double(yInChapter / max(1, frame.height))))
        followState.lastFraction = fraction
        // Carried is not reading (§4.2). While a follow moves the page, the
        // movement is the follow's: your place is not saved on the way (the
        // follow's end keeps it, and so does closing), the fire is not fed,
        // and the stillness clock does not reset — a follower who never
        // touches the page goes "here, but still" like anyone else. The
        // place itself still travels, so "Mark 6" stays right.
        let carried = model.followingPersonID != nil
        // Position saves are cheap but not free — a scroll emits geometry
        // every frame, and the store persists on mutation.
        if Date().timeIntervalSince(lastPositionSave) > 2 {
            lastPositionSave = Date()
            // Being sent to a verse is not reading to it: your own place
            // waits until you do.
            if held == nil, !carried {
                model.savePosition(reading: reading, address: address)
            }
            if !model.readingQuietly {
                let following = model.followingPersonID
                Task {
                    await model.presence.present(
                        position: address, scrollFraction: fraction,
                        isIdle: false, following: following, activity: !carried)
                }
            }
        }
        if !carried, Date().timeIntervalSince(lastFuelRecord) > 25 {
            recordFuel(at: address)
        }
    }

    private func recordFuel(at address: VerseAddress? = nil) {
        lastFuelRecord = Date()
        model.recordReadingActivity(
            reading: reading,
            at: address ?? model.myPosition(in: reading))
    }
}

// S03 — the passage end: the one place with more than one thing to do.
// S03 — the passage end: the one place with more than one thing to do.
// Generous space, a hairline rule at the measure's width, the card (S08/S09),
// the continue control, and the Wave larger here as the deliberate close.
/// A licensed edition's own copyright line, as it sends it with every
/// chapter (A64): small and quiet, under the chapter it belongs to. Nothing
/// for the bundled public-domain texts.
struct EditionCopyright: View {
    let text: String?

    var body: some View {
        if let text, !text.isEmpty {
            Text(text)
                .font(RibbonType.ui(11))
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
    }
}

struct PassageEndView: View {
    @Environment(AppModel.self) private var model
    let reading: Reading
    /// The page's margin (A69), so the rule keeps to the words' width.
    var margin: CGFloat = 0
    let chapter: Int
    var copyright: String?
    let nextChapterTitle: String
    var onContinue: () -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(spacing: 26) {
            Spacer().frame(height: 34)
            EditionCopyright(text: copyright)
            HairlineRule()
                .padding(.leading, 36 + margin)
                .padding(.trailing, 26 + margin)

            if let room = model.room(of: reading) {
                // Ribbon's card, and the room's own question beside it
                // when someone has asked one (A75).
                ForEach(model.cards(for: reading, chapter: chapter)) { card in
                    ReflectionCardView(card: card, reading: reading, room: room)
                        .padding(.horizontal, 24)
                        // Set down, it leaves without ceremony — which is
                        // not the same as leaving between two frames.
                        .transition(.opacity)
                }
                AskTheRoomView(reading: reading, chapter: chapter, room: room)
                    .padding(.horizontal, 24)
            }

            Button(action: onContinue) {
                Text(nextChapterTitle)
                    .font(RibbonType.uiMedium(17))
                    .foregroundStyle(Palette.text)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(.plain)
            // The Wave is drawn at 28 pt; its touch target is not (the
            // pencil-only close on iPad was exactly this).
            Button(action: onClose) {
                WaveMark(color: Palette.text.opacity(0.45))
                    .frame(width: 28, height: 28)
                    .frame(width: 72, height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Copy.closeTheBook)
            Spacer().frame(height: 30)
        }
    }
}

/// What the page has selected (A62): written as the system's selection
/// moves, read by the toolbar and the panel and by nothing else in the
/// screen's body, so a handle crossing a word redraws only them.
@MainActor
@Observable
final class PageSelection {
    /// The selection as a mark would be made of it; nil when nothing is.
    var range: VerseRange?
    /// The chapter it is in.
    var chapter: Int?
    /// When it is one word, where that word starts in its verse's own
    /// text: the word held, which the original line says (A60, §7.5).
    var held: Int?
}

extension PageEnds {
    /// A stored stretch, as the page counts it: the same verses and offsets.
    init(_ range: VerseRange) {
        self.init(startVerse: range.startVerse, startChar: range.startChar, endVerse: range.endVerse, endChar: range.endChar)
    }
}

/// The sweep up from the Wave (I46), and the pull down the ribbon (I47): a
/// pan of UIKit's own, because the page is a scroll view, and a scroll
/// view's pan takes any vertical drag before a SwiftUI gesture over it can —
/// the page scrolled under the finger and never lifted. This one begins only
/// on a drag the way home, and the page's scrolling waits for it to fail, so
/// a tap still does what it does and a drag anywhere else still reads on.
/// Measured on the window, not on the page, which moves under the finger.
struct HomeSweep: UIGestureRecognizerRepresentable {
    /// The way home: up from the Wave, or down with the ribbon.
    var downward = false
    /// Whether it begins on a drag across, as well as on one the way home:
    /// the ribbon is taken hold of and moved about before it is pulled.
    var takesSideways = false
    /// How far the finger has come that way, in points.
    var onChanged: (CGFloat) -> Void
    /// How far, and how fast it was going that way when it let go.
    var onEnded: (CGFloat, CGFloat) -> Void
    /// How far the finger has come across, and where on the screen it took
    /// hold — said just before each `onChanged`.
    var onAcross: (CGFloat, CGPoint) -> Void = { _, _ in }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(downward: downward, sideways: takesSideways)
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let way: CGFloat = downward ? 1 : -1
        let moved = pan.translation(in: nil)
        let along = max(0, way * moved.y)
        switch pan.state {
        case .changed:
            let at = pan.location(in: nil)
            onAcross(moved.x, CGPoint(x: at.x - moved.x, y: at.y - moved.y))
            onChanged(along)
        case .ended, .cancelled, .failed: onEnded(along, way * pan.velocity(in: nil).y)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let downward: Bool
        let sideways: Bool

        init(downward: Bool, sideways: Bool) {
            self.downward = downward
            self.sideways = sideways
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return false }
            let v = pan.velocity(in: nil)
            let homeward = downward ? v.y : -v.y
            if sideways, abs(v.x) > abs(v.y) { return true }
            return homeward > 0 && abs(v.y) > abs(v.x)
        }

        func gestureRecognizer(
            _ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            other.view is UIScrollView
        }
    }
}
