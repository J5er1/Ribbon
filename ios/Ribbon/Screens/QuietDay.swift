import SwiftUI
import RibbonCore

// The fire sheet's own pieces (I48), kept from the room they were made for:
// the quiet day, held to be marked, and a fire that stirs when shaken.

/// The quiet day, held (I47): a warm panel raised off the cover with the
/// banked coals it makes. Held, its warmth fills across it from the coals,
/// and when it is full the day is marked; let go early and it drains back.
/// A quiet day is marked once a day: then it says so, and holds nothing.
struct QuietDayHold: View {
    var marked: Bool
    var onMarked: () -> Void

    @State private var fill: CGFloat = 0
    private static let hold = 1.0

    var body: some View {
        HStack(spacing: 14) {
            BankedCoals()
                .frame(width: 40, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.markAQuietDay)
                    .font(RibbonType.displayMedium(18))
                    .foregroundStyle(Color(hex: "E6CFA2").opacity(marked ? 0.55 : 0.95))
                    .shadow(color: .black.opacity(0.7), radius: 0, y: -1)
                Text(marked ? Copy.quietDayMarked : Copy.quietDayHold)
                    .font(RibbonType.ui(13))
                    .foregroundStyle(FootInk.detail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(minHeight: 64)
        .background {
            let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            ZStack(alignment: .leading) {
                shape.fill(Color(hex: "2F241B"))
                // The warmth, filling as it is held.
                GeometryReader { proxy in
                    Rectangle()
                        .fill(Palette.flameDeep.opacity(0.32))
                        .frame(width: proxy.size.width * fill)
                }
                .clipShape(shape)
                shape.strokeBorder(Color(hex: "8A6A4A").opacity(0.5), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
        }
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: Self.hold, maximumDistance: 24) {
            guard !marked else { return }
            onMarked()
        } onPressingChanged: { pressing in
            guard !marked else { return }
            if pressing {
                withAnimation(.linear(duration: Self.hold)) { fill = 1 }
            } else {
                // Let go early — a tap, most likely: the warmth shows how
                // far it got, at least a little of it, and drains, so the
                // row says it is a thing to hold.
                let shown = max(fill, 0.16)
                withAnimation(.easeOut(duration: 0.15)) { fill = shown }
                withAnimation(.easeIn(duration: 0.45).delay(0.15)) { fill = 0 }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Copy.markAQuietDay) {
            if !marked { onMarked() }
        }
    }
}

/// The colours the cover's words come in.
enum FootInk {
    static let detail = Color(hex: "BFA982").opacity(0.8)
}

/// A fire banked for a quiet day (§4.7), small, for the quiet day's row
/// (I47): a mound of coals under ash, glowing between them, and no flame.
private struct BankedCoals: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            // The glow they keep.
            context.fill(
                Path(ellipseIn: CGRect(x: w * 0.05, y: h * 0.45, width: w * 0.9, height: h * 0.5)),
                with: .color(Palette.flameCore.opacity(0.28)))
            // The coals, heaped.
            let coals: [CGRect] = [
                CGRect(x: w * 0.12, y: h * 0.58, width: w * 0.34, height: h * 0.28),
                CGRect(x: w * 0.52, y: h * 0.58, width: w * 0.36, height: h * 0.28),
                CGRect(x: w * 0.30, y: h * 0.40, width: w * 0.40, height: h * 0.30),
            ]
            for coal in coals {
                context.fill(Path(ellipseIn: coal), with: .color(Color(hex: "5A4D44")))
            }
            // Fire between them, under the ash.
            var cracks = Path()
            cracks.move(to: CGPoint(x: w * 0.36, y: h * 0.70))
            cracks.addLine(to: CGPoint(x: w * 0.50, y: h * 0.66))
            cracks.addLine(to: CGPoint(x: w * 0.62, y: h * 0.72))
            cracks.move(to: CGPoint(x: w * 0.44, y: h * 0.52))
            cracks.addLine(to: CGPoint(x: w * 0.56, y: h * 0.56))
            context.stroke(cracks, with: .color(Palette.flameBright.opacity(0.9)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// A panel pressed into the leather: darker than the cover, edged in its
/// shadow. Flat: the owner had *"too many gradients"*.
struct Pressed<S: InsettableShape>: View {
    var shape: S

    var body: some View {
        ZStack {
            shape.fill(Color.black.opacity(0.26))
            shape.strokeBorder(Color.black.opacity(0.45), lineWidth: 1)
        }
    }
}

/// A fire shaken (I47: *"shaking the phone should ... effect the fire"*):
/// it flares up, swaying from its foot this way and that, and settles over
/// a second and a half, as a fire stirred does. Nothing under reduce
/// motion.
struct Shaken: ViewModifier {
    var since: Date?
    var still: Bool

    func body(content: Content) -> some View {
        if let since, !still {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: Date.now.timeIntervalSince(since) > 1.6)) { context in
                let t = context.date.timeIntervalSince(since)
                let fade = t < 1.6 ? exp(-t / 0.45) : 0
                content
                    .rotationEffect(.degrees(9 * fade * sin(t * 2 * .pi / 0.42)), anchor: .bottom)
                    .scaleEffect(x: 1 - 0.04 * fade, y: 1 + 0.22 * fade, anchor: .bottom)
                    .brightness(0.12 * fade)
            }
        } else {
            content
        }
    }
}
