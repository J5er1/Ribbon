import SwiftUI
import RibbonCore

// The ribbon that lies in the book, and its way up into it (I47).

/// The ribbon in the book: the logo's, flat, in your own colour (I48). It
/// was satin, with a sheen and a weave (I47), and at the width a margin
/// allows that was only noise.
struct SatinRibbon: View {
    static let colour = Color(hex: "C2CF5A")
    /// Yours, in the book (I48): the colour your ribbon hangs in at home,
    /// so that it is one ribbon wherever it is seen.
    @Environment(\.ribbonColour) private var ribbonColour

    var body: some View {
        LogoRibbon()
            .fill(ribbonColour)
            .accessibilityHidden(true)
    }
}

/// The foot's ribbon, carried up into the book (I47): one movement, on the
/// page's own spring. As the page comes up from the foot, the ribbon is
/// drawn up with it out of its slot — its top to the book's leather head,
/// its tail to the reading line — and lands where the page's own ribbon
/// hangs (`PageRibbon`), which takes over from it there. The root draws it
/// over everything, and moves `rise` from 0 to 1 with the page.
struct RibbonFlight: View {
    @Environment(AppModel.self) private var model
    /// Where the foot's ribbon was, in global coordinates.
    let from: CGRect
    /// 0 in the foot, 1 on the page.
    var rise: CGFloat

    var body: some View {
        GeometryReader { outer in
            let safeTop = outer.safeAreaInsets.top
            GeometryReader { proxy in
                let origin = proxy.frame(in: .global).origin
                // The page's column and margin (A69), worked out as the
                // page works them out.
                let column = min(proxy.size.width, 680)
                let margin = ReadingTheme.margin(
                    requested: model.settings.marginRequested, columnWidth: column,
                    fontSize: CGFloat(model.settings.scriptureSize))
                let page = PageRibbon.place(
                    screen: proxy.size, safeTop: safeTop,
                    columnWidth: column, margin: margin)
                SatinRibbon()
                    .modifier(RibbonFlightPlacement(
                        rise: rise,
                        from: from.offsetBy(dx: -origin.x, dy: -origin.y),
                        toX: page.x, toTop: page.top, toTail: page.tail))
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Where the ribbon is at `rise` of its way from the foot to the page:
/// animatable, so the root's spring moves it frame by frame.
private struct RibbonFlightPlacement: ViewModifier, Animatable {
    var rise: CGFloat
    let from: CGRect
    let toX: CGFloat
    let toTop: CGFloat
    let toTail: CGFloat

    var animatableData: CGFloat {
        get { rise }
        set { rise = newValue }
    }

    func body(content: Content) -> some View {
        let p = min(max(rise, 0), 1)
        let top = from.minY + (toTop - from.minY) * p
        let tail = from.maxY + (toTail - from.maxY) * p
        let length = max(from.height, tail - top)
        let width = from.width + (PageRibbon.width - from.width) * p
        let x = from.midX + (toX - from.midX) * p
        return content
            .frame(width: width, height: length)
            .position(x: x, y: top + length / 2)
    }
}

private struct RibbonColourKey: EnvironmentKey {
    static let defaultValue = SatinRibbon.colour
}

extension EnvironmentValues {
    /// The colour of the ribbon in the book.
    var ribbonColour: Color {
        get { self[RibbonColourKey.self] }
        set { self[RibbonColourKey.self] = newValue }
    }
}
