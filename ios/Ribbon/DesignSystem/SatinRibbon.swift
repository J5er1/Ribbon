import SwiftUI
import RibbonCore

// The ribbon that lies in the book, and its way up into it (I47).

/// A satin ribbon (I47): one colour, a soft sheen down it where the light
/// falls, the faint grain of the weave, and a swallowtail. It was shaded
/// harder — dark selvedges, a bright stripe, a fold darkening one side of
/// the tail — and the owner found it *"weird and too harsh"*.
///
/// With `glint`, a band of light runs up it every few seconds, from the
/// tail to where it comes out — the way it is pulled.
struct SatinRibbon: View {
    var glint = false

    /// A glint every so often, and how long it takes to run up.
    private static let period = 4.2
    private static let run = 1.1
    static let colour = Color(hex: "C2CF5A")
    /// Yours, in the book (I48): the colour your ribbon hangs in at home,
    /// so that it is one ribbon wherever it is seen.
    @Environment(\.ribbonColour) private var ribbonColour

    var body: some View {
        Group {
            if glint {
                TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.period)
                    canvas(glintAt: t < Self.run ? t / Self.run : nil)
                }
            } else {
                canvas(glintAt: nil)
            }
        }
        .shadow(color: .black.opacity(0.45), radius: 1.5, x: 1, y: 2)
        .accessibilityHidden(true)
    }

    /// `glintAt`: how far up the ribbon the light has run, 0...1, or none.
    private func canvas(glintAt progress: Double?) -> some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let notch: CGFloat = min(9, w * 0.6)
            var shape = Path()
            shape.move(to: .zero)
            shape.addLine(to: CGPoint(x: w, y: 0))
            shape.addLine(to: CGPoint(x: w, y: h))
            shape.addLine(to: CGPoint(x: w / 2, y: h - notch))
            shape.addLine(to: CGPoint(x: 0, y: h))
            shape.closeSubpath()
            var satin = context
            satin.clip(to: shape)
            satin.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ribbonColour))
            // The sheen: a soft band of light down it, a little left of the
            // middle, where satin catches it.
            satin.fill(
                Path(CGRect(x: w * 0.22, y: 0, width: w * 0.36, height: h)),
                with: .color(.white.opacity(0.13)))
            // The weave, faint.
            var weave = Path()
            var y: CGFloat = 1
            while y < h {
                weave.move(to: CGPoint(x: 0, y: y))
                weave.addLine(to: CGPoint(x: w, y: y))
                y += 2
            }
            satin.stroke(weave, with: .color(.black.opacity(0.05)), lineWidth: 0.5)
            // The glint, running up: quick from the tail, slowing as it
            // reaches the slot, and fading as it goes.
            if let progress {
                let eased = 1 - pow(1 - progress, 2)
                let band: CGFloat = 26
                let top = (h + band) * (1 - eased) - band
                satin.fill(
                    Path(CGRect(x: 0, y: top, width: w, height: band)),
                    with: .color(.white.opacity(0.22 * (1 - progress * 0.6))))
            }
        }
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
