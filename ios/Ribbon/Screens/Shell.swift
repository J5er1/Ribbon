import SwiftUI
import RibbonCore

// The four places (I48). The room was one screen with everything on it, and
// the owner said of its redesign that *"it feels like you have no idea where
// to go or what to do"*. Now there are four, always in reach of a thumb:
// your open book, all the books, what has been kept, and who you read with.

enum Place: Int, CaseIterable, Hashable {
    case home, books, saved, together

    var title: String {
        switch self {
        case .home: Copy.home
        case .books: Copy.books
        case .saved: Copy.saved
        case .together: Copy.together
        }
    }
}

struct Shell: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let room: Room
    @Binding var place: Place
    var onOpen: (Reading, ReadingPlace?) -> Void
    /// Home's own ribbon taken hold of, and where it was.
    var onRibbon: (Reading, CGRect) -> Void
    var ribbonAway: Bool
    var onRoom: () -> Void
    var onSettings: () -> Void
    /// Covered by the book or the menu: whatever is under the clock there
    /// is not this.
    var covered: Bool

    /// The places visited: built once, and kept, so that each is where it
    /// was left.
    @State private var visited: Set<Place> = []
    /// Which places have a light cloth under the clock.
    @State private var light: Set<Place> = [.home, .together]
    @State private var choosingRoom = false

    var body: some View {
        ZStack {
            GrainBackground()
            ForEach(Place.allCases, id: \.self) { one in
                if one == place || visited.contains(one) {
                    page(one)
                        .opacity(one == place ? 1 : 0)
                        .allowsHitTesting(one == place)
                        .accessibilityHidden(one != place)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { PlaceBar(place: $place, ink: myInk) }
        .onAppear { visited.insert(place) }
        .onChange(of: place) { _, now in visited.insert(now) }
        .onChange(of: !covered && light.contains(place), initial: true) { _, under in
            model.clothUnderClock = under
        }
        .sheet(isPresented: $choosingRoom) { ReadingWithSheet() }
    }

    private var myInk: Ink {
        model.me.map { model.ribbonInk(of: $0.id, in: room) } ?? .indigo
    }

    private func clock(_ one: Place) -> (Bool) -> Void {
        { isLight in
            if isLight { light.insert(one) } else { light.remove(one) }
        }
    }

    @ViewBuilder
    private func page(_ one: Place) -> some View {
        switch one {
        case .home:
            HomeScreen(
                room: room, ribbonAway: ribbonAway,
                onOpen: onOpen, onRibbon: onRibbon,
                onChooseRoom: { choosingRoom = true }, onSettings: onSettings,
                onRoom: onRoom, onBooks: { place = .books }, onLight: clock(.home))
        case .books:
            BooksScreen(room: room, onOpen: onOpen)
        case .saved:
            SavedScreen(room: room, onOpen: onOpen, onLight: clock(.saved))
        case .together:
            TogetherScreen(room: room, onRoom: onRoom, onSettings: onSettings, onLight: clock(.together))
        }
    }
}

/// The bar along the foot. The place you are in has your own ribbon laid
/// over the bar's edge, and it slides along to the next.
private struct PlaceBar: View {
    @Binding var place: Place
    var ink: Ink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var marker

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Place.allCases, id: \.self) { one in
                let here = one == place
                Button {
                    withAnimation(RibbonMotion.handled(still: reduceMotion)) { place = one }
                } label: {
                    VStack(spacing: 5) {
                        PlaceIcon(place: one)
                            .frame(width: 26, height: 26)
                        Text(one.title)
                            .font(.custom("AlegreyaSans-Medium", size: 14, relativeTo: .caption))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(here ? Palette.text : PageInk.muted)
                    .padding(.top, 14)
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: .top)
                    .overlay(alignment: .top) {
                        if here {
                            LogoRibbon()
                                .fill(ink.color)
                                .frame(width: 10, height: 13)
                                .matchedGeometryEffect(id: "marker", in: marker)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(one.title)
                .accessibilityAddTraits(here ? [.isSelected] : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, 8)
        .readableColumn()
        .background {
            Color(hex: "14120D")
                .overlay(alignment: .top) { HairlineRule() }
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

struct PlaceIcon: View {
    var place: Place

    var body: some View {
        switch place {
        case .home: Image(systemName: "book").font(.system(size: 20, weight: .medium))
        case .books: Image(systemName: "books.vertical").font(.system(size: 20, weight: .medium))
        case .saved: Image(systemName: "highlighter").font(.system(size: 20, weight: .medium))
        case .together:
            // Two ribbons, hanging side by side: the people.
            HStack(alignment: .top, spacing: 3) {
                LogoRibbon().stroke(lineWidth: 1.7).frame(width: 8, height: 21)
                LogoRibbon().stroke(lineWidth: 1.7).frame(width: 8, height: 17)
            }
        }
    }
}

private struct ClockOver: ViewModifier {
    @Environment(AppModel.self) private var model
    var light: Bool

    func body(content: Content) -> some View {
        content
            .preferredColorScheme(light ? .light : .dark)
            .onChange(of: light, initial: true) { _, now in model.clockOver = now }
            .onDisappear { model.clockOver = nil }
    }
}

extension View {
    /// The clock over a page that covers everything else: dark on a light
    /// cloth, light on the ground. The window listens only to its root, so
    /// the root is told; a full-screen cover listens to its own page.
    func clock(overLight light: Bool) -> some View { modifier(ClockOver(light: light)) }
}

/// Tells a place whether its cloth is still under the clock, as it scrolls.
struct ClothUnderClock: ViewModifier {
    var clothHeight: CGFloat
    var onLight: (Bool) -> Void

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top < clothHeight - 52
        } action: { _, light in onLight(light) }
    }
}
