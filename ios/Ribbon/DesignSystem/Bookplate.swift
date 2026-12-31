import SwiftUI

// The buttons (I48). Owner: *"I'm not the biggest fan of the buttons"*, and,
// of four ways to draw them, chose the bookplate: a plain plate with small
// corners, the words set in Literata at its left, and a round lime arrow at
// its right. Cream on the dark; ink on a cloth or a light page.
//
// Three strengths and no more. The plate is the one thing a screen asks of
// you. The outline is the other thing you might do. Plain words are the way
// past.

enum PlateTone {
    /// On the dark ground: a cream plate.
    case dark
    /// On a cloth: an ink one.
    case cloth

    var fill: Color { self == .dark ? Palette.text : BookCloth.ink }
    var words: Color { self == .dark ? BookCloth.ink : Palette.text }
    /// Words that stand on the ground itself.
    var plain: Color { self == .dark ? Palette.text : BookCloth.ink }
}

/// The plate gives a little, and its arrow goes on a little.
private struct PlateStyle: ButtonStyle {
    var tone: PlateTone
    var ready: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        HStack(spacing: 12) {
            configuration.label
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "arrow.right")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(BookCloth.ink)
                .offset(x: pressed && !reduceMotion ? 4 : 0)
                .frame(width: 44, height: 44)
                .background(Circle().fill(ready ? Palette.chartreuse : BookCloth.ink.opacity(0.18)))
        }
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .padding(.vertical, 10)
        .frame(minHeight: 64)
        .background(
            ready ? tone.fill : Color(hex: "8A8478"),
            in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
        .contentShape(Rectangle())
        .scaleEffect(pressed && !reduceMotion ? 0.98 : 1)
        .opacity(pressed && reduceMotion ? 0.8 : 1)
        .animation(RibbonMotion.touched, value: pressed)
        .animation(RibbonMotion.arrive, value: ready)
    }
}

/// The one thing a screen asks of you.
struct Bookplate: View {
    var title: String
    var tone: PlateTone = .dark
    /// Not ready says so by its colour, and takes no tap.
    var ready = true
    /// Somebody is there: a dot in their ink before the words.
    var dot: Color?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let dot { Circle().fill(dot).frame(width: 9, height: 9) }
                PlateWords(title: title, tone: tone)
            }
        }
        .buttonStyle(PlateStyle(tone: tone, ready: ready))
        .disabled(!ready)
        .hoverEffect(.lift)
    }
}

/// The same plate around something that brings its own tap: a share link.
struct PlateWords: View {
    var title: String
    var tone: PlateTone = .dark

    var body: some View {
        Text(title)
            .font(RibbonType.displayMedium(20))
            .foregroundStyle(tone.words)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// Dresses a `ShareLink` or a `NavigationLink` as the plate.
    func plated(_ tone: PlateTone = .dark) -> some View {
        buttonStyle(PlateStyle(tone: tone, ready: true))
    }
}

/// The other thing you might do: the same plate, empty.
struct OutlinePlate: View {
    var title: String
    var tone: PlateTone = .dark
    var destructive = false
    var action: () -> Void

    var body: some View {
        let colour = destructive ? Color(hex: "F08D80") : tone.plain
        Button(action: action) {
            Text(title)
                .font(RibbonType.uiMedium(18))
                .foregroundStyle(colour)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .padding(.horizontal, 20)
                .overlay(
                    RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
                        .strokeBorder(colour.opacity(0.28), lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

/// The way past: words, and a finger's height to tap.
struct PlainPlate: View {
    var title: String
    var tone: PlateTone = .dark
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(RibbonType.uiMedium(17))
                .foregroundStyle(tone.plain)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.horizontal, 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

/// A round control in a corner.
struct RoundControl: View {
    var symbol: String
    var label: String
    var tone: PlateTone = .dark
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(tone.plain)
                .frame(width: 44, height: 44)
                .background(Circle().fill(tone == .dark ? Color(hex: "25221B") : BookCloth.ink.opacity(0.12)))
                .contentShape(Circle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(label)
    }
}

/// A line of the page that leads somewhere: what it is, a word about it,
/// and a hairline under it. No box.
struct PageRow<Mark: View>: View {
    var title: String
    var detail: String?
    var leads = true
    var mark: Mark

    init(_ title: String, detail: String? = nil, leads: Bool = true, @ViewBuilder mark: () -> Mark) {
        self.title = title
        self.detail = detail
        self.leads = leads
        self.mark = mark()
    }

    var body: some View {
        HStack(spacing: 14) {
            mark
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(RibbonType.uiMedium(18))
                    .foregroundStyle(Palette.text)
                if let detail {
                    Text(detail)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(PageInk.muted)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if leads { Chevron() }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .overlay(alignment: .bottom) { HairlineRule() }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension PageRow where Mark == EmptyView {
    init(_ title: String, detail: String? = nil, leads: Bool = true) {
        self.init(title, detail: detail, leads: leads) { EmptyView() }
    }
}

enum PageInk {
    /// The quiet ink, a shade lighter than the old one so that it reads at
    /// 16 points on the ground.
    static let muted = Color(hex: "A89D8B")
    static let raised = Color(hex: "181611")
    static let field = Color(hex: "25221B")
    static let margin: CGFloat = 24
}

/// Where you type to find something.
struct SearchField: View {
    @Binding var text: String
    var prompt: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(PageInk.muted)
                .accessibilityHidden(true)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(PageInk.muted))
                .font(RibbonType.ui(18))
                .foregroundStyle(Palette.text)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .focused($focused)
                .accessibilityLabel(prompt)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(PageInk.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.clearTheSearch)
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, text.isEmpty ? 18 : 4)
        .frame(minHeight: 56)
        .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
                .strokeBorder(Palette.chartreuse.opacity(focused ? 0.8 : 0), lineWidth: 1.5)
        }
        .animation(RibbonMotion.arrive, value: focused)
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }
}
