import SwiftUI
import RibbonCore

// Shown round (I48), for people who already use Ribbon. Owner: *"and also
// have a existing user onboarding"*. They have a book open and people in it,
// so it is told with those: their own cloth, their own ribbon, their own
// place. It asks one thing, the colour they would like to be, and says
// where the rest has gone. Every step has a way straight past it.

struct RoundTour: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onDone: () -> Void

    enum Step { case hello, ribbon, home, places, end }
    @State private var step = Step.hello

    init(onDone: @escaping () -> Void) { self.onDone = onDone }

#if DEBUG
    init(sample: Step, onDone: @escaping () -> Void) {
        self.onDone = onDone
        _step = State(initialValue: sample)
    }
#endif

    var body: some View {
        GeometryReader { outer in
            ZStack(alignment: .top) {
                Palette.ground.ignoresSafeArea()
                scene(safeTop: outer.safeAreaInsets.top, height: outer.size.height)
                    .ignoresSafeArea()
                words
                    .padding(.top, share * outer.size.height + 8)
            }
        }
        .preferredColorScheme(.dark)
        .overlay(alignment: .topTrailing) {
            if step != .hello, step != .end {
                RoundControl(symbol: "xmark", label: Copy.roundSkip, tone: .cloth, action: onDone)
                    .padding(.trailing, PageInk.margin)
                    .padding(.top, 8)
            }
        }
    }

    private var room: Room? { model.currentRoom }
    private var reading: Reading? { room.flatMap { model.openReading(in: $0) } }

    private var share: CGFloat {
        switch step {
        case .hello: 0.5
        case .ribbon: 0.32
        case .home: 0.5
        case .places: 0.16
        case .end: 0.5
        }
    }

    private func go(_ next: Step) {
        withAnimation(reduceMotion ? RibbonMotion.arrive : RibbonMotion.cover) { step = next }
    }

    // MARK: Their own book

    private static let falls: [CGFloat] = [0.54, 0.38, 0.48]

    private func scene(safeTop: CGFloat, height: CGFloat) -> some View {
        let tall = share * height + safeTop
        let bookID = reading?.bookID ?? "RUT"
        return ZStack(alignment: .topLeading) {
            ClothShape().fill(BookCloth.color(bookID)).frame(height: tall)
            HStack(alignment: .top, spacing: 14) {
                if let room, let me = model.me {
                    let others = step == .ribbon ? [] : Array(model.members(of: room).filter { $0.personID != me.id }.prefix(3))
                    PersonRibbon(
                        ink: model.ribbonInk(of: me.id, in: room), letter: me.monogram, width: 52,
                        length: mineLength(tall, safeTop))
                    ForEach(Array(others.enumerated()), id: \.element.id) { index, member in
                        PersonRibbon(
                            ink: model.ribbonInk(of: member.personID, in: room),
                            letter: model.person(member.personID)?.monogram ?? "", width: 52,
                            length: step == .places ? safeTop + 44 : tall * Self.falls[index],
                            delay: Double(index + 1) * 0.09)
                    }
                }
            }
            .padding(.leading, PageInk.margin)
            if step == .home || step == .hello || step == .end {
                VStack(alignment: .leading, spacing: 14) {
                    if let reading {
                        Text(model.myPosition(in: reading).chapterFormatted)
                            .font(RibbonType.displayMedium(48))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    if step == .home {
                        // The button as Home has it; a picture of it here.
                        Bookplate(title: Copy.keepReading, tone: .cloth) {}
                            .allowsHitTesting(false)
                    }
                }
                .foregroundStyle(BookCloth.ink)
                .padding(.horizontal, PageInk.margin)
                .padding(.bottom, 44)
                .frame(maxWidth: .infinity, maxHeight: tall, alignment: .bottomLeading)
                .frame(height: tall, alignment: .bottomLeading)
                .transition(passage)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }

    private func mineLength(_ tall: CGFloat, _ safeTop: CGFloat) -> CGFloat {
        switch step {
        case .places: safeTop + 60
        case .ribbon: tall * 0.8
        default: tall * 0.44
        }
    }

    private var passage: AnyTransition {
        let arrives = AnyTransition.opacity.combined(with: reduceMotion ? AnyTransition.identity : AnyTransition.offset(x: 0, y: 24))
        return .asymmetric(
            insertion: arrives.animation(RibbonMotion.settle.delay(0.18)),
            removal: .opacity.animation(.easeOut(duration: 0.12)))
    }

    // MARK: What is said

    private var words: some View {
        ZStack(alignment: .top) {
            switch step {
            case .hello:
                StepPage(
                    title: Copy.roundHello(model.me.map { firstName($0.name) }), detail: Copy.roundHelloBody,
                    button: Copy.roundStart, action: { go(.ribbon) }
                ) {
                    PlainPlate(title: Copy.roundSkip, action: onDone).padding(.horizontal, -20)
                }
                .transition(passage)
            case .ribbon:
                StepPage(
                    title: Copy.roundRibbon, detail: Copy.roundRibbonBody,
                    button: Copy.roundRibbonKept, action: { keepRibbon(); go(.home) }
                ) {
                    if let room, let me = model.me {
                        InkGrid(chosen: model.ribbonInk(of: me.id, in: room), taken: model.inksTaken(in: room)) {
                            model.pickInk($0, in: room)
                        }
                    }
                }
                .transition(passage)
            case .home:
                StepPage(
                    title: Copy.roundHome, detail: Copy.roundHomeBody,
                    button: Copy.next, action: { go(.places) }
                ) { EmptyView() }
                    .transition(passage)
            case .places:
                StepPage(
                    title: Copy.roundPlaces, detail: nil,
                    button: Copy.next, action: { go(.end) }
                ) {
                    VStack(alignment: .leading, spacing: 0) {
                        place(.books, Copy.books, Copy.roundBooks)
                        place(.saved, Copy.saved, Copy.roundSaved)
                        place(.together, Copy.together, Copy.roundTogether)
                        PageRow(Copy.settings, detail: Copy.roundSettings, leads: false) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(Palette.chartreuse)
                                .frame(width: 40)
                        }
                    }
                }
                .transition(passage)
            case .end:
                StepPage(
                    title: Copy.roundEnd, detail: Copy.roundEndBody,
                    button: Copy.done, action: onDone
                ) { EmptyView() }
                    .transition(passage)
            }
        }
    }

    private func place(_ one: Place, _ title: String, _ detail: String) -> some View {
        PageRow(title, detail: detail, leads: false) {
            PlaceIcon(place: one)
                .foregroundStyle(Palette.chartreuse)
                .frame(width: 40, height: 26)
        }
    }

    /// The colour shown is theirs once they say so, picked or not, unless
    /// they had one already.
    private func keepRibbon() {
        guard let room, let me = model.me, model.myMembership(in: room)?.ink == nil else { return }
        model.pickInk(model.ribbonInk(of: me.id, in: room), in: room)
    }
}

/// Where it stands in the window: over the room, under the launch mark, as
/// what's new does. It goes down as a book does.
struct RoundCover: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if model.showingRound {
                RoundTour { model.shownRound() }
                    .transition(.asymmetric(
                        insertion: .identity,
                        removal: reduceMotion ? AnyTransition.opacity : AnyTransition.move(edge: .bottom)))
            }
        }
        .animation(RibbonMotion.cover, value: model.showingRound)
    }
}
