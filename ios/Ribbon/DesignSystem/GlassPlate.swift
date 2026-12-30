import SwiftUI

// The materials of the redesign (I47). Glass, dark and warm and lit along
// its top edge, for a page's tiles (`TileFinish.glass`); and, after the
// owner's turn toward the apps of the 2010s, the leather of the book's
// cover for the foot of a screen, and the stone the fire stands on — the
// glass things lie on real ones.

/// The page going into the dark under the clock.
struct PageHead: View {
    /// As tall as the status bar, and the fade under it.
    static func height(safeTop: CGFloat) -> CGFloat { max(safeTop, 20) + 14 }

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: Palette.ground, location: 0),
                .init(color: Palette.ground, location: 0.78),
                .init(color: Palette.ground.opacity(0), location: 1),
            ],
            startPoint: .top, endPoint: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The stone the fire stands on (I47): a flat slab seen from a little
/// above, dark at its edges and warm where the fire lights it.
struct Hearthstone: View {
    var warmth: Double = 1

    var body: some View {
        ZStack {
            // Its edge, below the top face.
            Ellipse()
                .fill(LinearGradient(
                    colors: [Color(hex: "2A211A"), Color(hex: "0E0B09")],
                    startPoint: .top, endPoint: .bottom))
                .frame(width: 300, height: 58)
                .offset(y: 9)
            // Its top face, lit.
            Ellipse()
                .fill(EllipticalGradient(
                    stops: [
                        .init(color: Color(hex: "5A4A3D").opacity(0.55 + 0.45 * warmth), location: 0),
                        .init(color: Color(hex: "3A2C21"), location: 0.45),
                        .init(color: Color(hex: "1B1511"), location: 1),
                    ],
                    center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                .frame(width: 300, height: 56)
            // Its grain, faint.
            Image("PaperGrain")
                .resizable(resizingMode: .tile)
                .opacity(0.25)
                .blendMode(.overlay)
                .frame(width: 300, height: 56)
                .clipShape(Ellipse())
            // The rim catching the light.
            Ellipse()
                .strokeBorder(
                    LinearGradient(
                        colors: [Palette.flameBright.opacity(0.14 * warmth), .clear],
                        startPoint: .top, endPoint: .bottom),
                    lineWidth: 1)
                .frame(width: 300, height: 56)
        }
        .accessibilityHidden(true)
    }
}
