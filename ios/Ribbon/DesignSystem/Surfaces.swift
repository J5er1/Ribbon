import SwiftUI
import RibbonCore

// Paper and wells (build book §9.2, ledger A20/A23).
//
// Everything that is not the ground is one of two things. *Paper* sits on
// the room: a tile, a card, a sheet — surface colour with the grain on it.
// A *well* is a recess in the paper, or in the ground: the fire's hollow, a
// slider's track, a preview's frame. Both are drawn here and nowhere else.
//
// The edge. Surface and ground are 1.05:1 apart on this palette, which is
// exactly the distance a paper sheet is from a dark desk and exactly too
// little for a tile to have an edge on its own. So paper draws a one-point
// rule at its boundary. Not a border — the rule colour is the palette's own
// hairline, the same one under a section head — and it is what lets a tile
// stop where it stops.

extension View {
    /// A line of the page: nothing round it, and a hairline under it (I48).
    func tile() -> some View {
        overlay(alignment: .bottom) { HairlineRule() }
    }

    /// A well: the ground, with grain, sunk into whatever this sits on.
    func well() -> some View {
        modifier(TileModifier(recessed: true, edge: true))
    }

    /// Paper in a shape of the caller's own — a sheet, a capsule of a card.
    func paper(_ shape: TileShape, edge: Bool = true) -> some View {
        modifier(TileModifier(recessed: false, edge: edge))
            .environment(\.tileShape, shape)
    }

    func well(_ shape: TileShape) -> some View {
        modifier(TileModifier(recessed: true, edge: true))
            .environment(\.tileShape, shape)
    }
}

private struct TileModifier: ViewModifier {
    var recessed: Bool
    var edge: Bool
    @Environment(\.tileShape) private var tile

    func body(content: Content) -> some View {
        let shape = tile.shape
        paper(content, shape: shape)
    }

    private func paper(_ content: Content, shape: some InsettableShape) -> some View {
        content
            .clipShape(shape)
            .background {
                ZStack {
                    shape.fill(recessed ? Palette.ground : Palette.surface)
                    Image("PaperGrain")
                        .resizable(resizingMode: .tile)
                        .opacity(0.035)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .clipShape(shape)
                    if edge {
                        shape.strokeBorder(Palette.rule, lineWidth: 1)
                    }
                }
            }
    }
}

/// A tile that takes a press: it gives under the finger by 2.5% on a
/// critically damped spring and comes back the same way. No wash, no
/// ripple, no overshoot (§9.1). Under reduce motion it does not move — it
/// dims a little instead, because movement becomes a fade under §11, not
/// nothing, and a press that nothing answers is a press the finger has to
/// wonder about.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .scaleEffect(pressed && !reduceMotion ? RibbonShape.pressedScale : 1)
            .opacity(pressed && reduceMotion ? 0.72 : 1)
            .animation(reduceMotion ? RibbonMotion.release : RibbonMotion.touched, value: pressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
}

// MARK: - The small furniture

/// A drawn chevron, 7 × 12, in the rule's weight — the one glyph the
/// settings use, because a system symbol is the one thing on these screens
/// that would look like somebody else's app.
struct Chevron: View {
    var pointsBack = false

    var body: some View {
        Path { p in
            if pointsBack {
                p.move(to: CGPoint(x: 7, y: 0))
                p.addLine(to: CGPoint(x: 1, y: 6))
                p.addLine(to: CGPoint(x: 7, y: 12))
            } else {
                p.move(to: CGPoint(x: 0, y: 0))
                p.addLine(to: CGPoint(x: 6, y: 6))
                p.addLine(to: CGPoint(x: 0, y: 12))
            }
        }
        .stroke(Palette.muted, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        .frame(width: 8, height: 12)
        .accessibilityHidden(true)
    }
}

/// The way back, in a 44-point target.
struct BackChevron: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Chevron(pointsBack: true)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.back)
    }
}

/// Air between things: a fixed breath of vertical space.
struct Air: View {
    var height: CGFloat
    init(_ height: CGFloat) { self.height = height }
    var body: some View { Color.clear.frame(height: height).accessibilityHidden(true) }
}

/// A section's name, in the running-head voice: small caps, a shade off
/// ivory, and a heading for a screen reader (§11). An optional detail
/// follows a middle dot in the muted colour — "Notifications · Mark".
struct SectionLabel: View {
    var title: String
    var detail: String?

    init(_ title: String, detail: String? = nil) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(RibbonType.displayMedium(22))
                .foregroundStyle(Palette.text)
            if let detail {
                Text(detail)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Groups and rows (S18–S22, ledger A23)

/// A stack of tiles with seams between them, the outer corners on the
/// group and the inner ones small, under an optional section label and
/// over an optional footnote. Each row draws its own paper in the corners
/// this group hands it, so a row is the same code alone and in company.
struct SettingsGroup<Content: View>: View {
    var title: String?
    var detail: String?
    var footnote: String?
    /// A footnote that changes while the screen is up ("This phone can
    /// sign you in now.") is announced when it does.
    var footnoteAnnounces = false
    var content: Content

    init(
        title: String? = nil, detail: String? = nil, footnote: String? = nil,
        footnoteAnnounces: Bool = false, @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.detail = detail
        self.footnote = footnote
        self.footnoteAnnounces = footnoteAnnounces
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                SectionLabel(title, detail: detail)
                    .padding(.horizontal, RibbonShape.textInset)
            }
            VStack(alignment: .leading, spacing: 0) { content }
            if let footnote {
                Text(footnote)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, RibbonShape.textInset)
                    .padding(.top, 2)
                    .accessibilityAddTraits(footnoteAnnounces ? .updatesFrequently : [])
            }
        }
    }
}

/// The text of a row: a title in ivory, and under it, when there is one,
/// the true small thing about it.
struct RowText: View {
    var title: String
    var subtitle: String?
    var titleColor: Color = Palette.text
    /// A few words of Scripture between the title and the subtitle — a
    /// version shown by what it says (S20, A67). Set as the page sets
    /// Scripture, a shade under ivory, and never more than three lines.
    var specimen: String? = nil
    /// The face the specimen is set in: Literata for a version, each
    /// typeface for itself (A69), at the size that looks like Literata's 16.
    var specimenFace: PageFace = PageFaces.literata
    /// The weight the specimen is set at, Literata's terms: Book, or Book
    /// with Bold Text (A69).
    var specimenWeight: Int = 400

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(RibbonType.uiMedium(18))
                .foregroundStyle(titleColor)
            if let specimen {
                Text(specimen)
                    .font(RibbonType.scripture(16, weight: specimenWeight, face: specimenFace))
                    .foregroundStyle(Palette.text.opacity(0.86))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 2)
            }
            if let subtitle {
                Text(subtitle)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

/// A row that leads somewhere, or does something: title, an optional
/// subtitle, an optional value in small caps, and a chevron when it leads.
struct SettingRow: View {
    var title: String
    var subtitle: String?
    var value: String?
    var chevron = true
    var action: () -> Void

    init(_ title: String, subtitle: String? = nil, value: String? = nil, chevron: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.chevron = chevron
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RowText(title: title, subtitle: subtitle)
                Spacer(minLength: 8)
                if let value {
                    Text(value).font(RibbonType.ui(16)).foregroundStyle(PageInk.muted)
                }
                if chevron {
                    Chevron()
                }
            }
            .padding(.horizontal, RibbonShape.textInset)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: subtitle == nil ? RibbonShape.rowHeight : RibbonShape.tallRowHeight, alignment: .leading)
            .contentShape(Rectangle())
            .tile()
        }
        .buttonStyle(.pressable)
        .accessibilityElement(children: .combine)
    }
}

/// A row with a switch on it — the drawn one (I41), and the whole row
/// takes the tap. Under the title, where a room of two makes it possible,
/// an example of the notification the switch lets through (A67).
struct SettingSwitch: View {
    var title: String
    var subtitle: String?
    var example: SettingExample?
    @Binding var isOn: Bool

    init(_ title: String, subtitle: String? = nil, example: SettingExample? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self.example = example
        self._isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 10) {
                RowText(title: title, subtitle: subtitle)
                if let example {
                    SettingExampleView(example: example)
                }
            }
        }
        .toggleStyle(RibbonToggleStyle(
            insets: EdgeInsets(top: 12, leading: RibbonShape.textInset, bottom: 12, trailing: RibbonShape.textInset),
            minHeight: subtitle == nil ? RibbonShape.rowHeight : RibbonShape.tallRowHeight))
        .tile()
    }
}

/// A row that states a fact and does nothing: a title and its value.
struct SettingValue: View {
    var title: String
    var value: String?
    var note: String?

    init(_ title: String, value: String? = nil, note: String? = nil) {
        self.title = title
        self.value = value
        self.note = note
    }

    var body: some View {
        HStack(spacing: 12) {
            RowText(title: title, subtitle: note)
            Spacer(minLength: 8)
            if let value {
                Text(value).font(RibbonType.ui(16)).foregroundStyle(PageInk.muted)
            }
        }
        .padding(.horizontal, RibbonShape.textInset)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: note == nil ? RibbonShape.rowHeight : RibbonShape.tallRowHeight, alignment: .leading)
        .tile()
        .accessibilityElement(children: .combine)
    }
}

/// A tile with one sentence on it.
struct SettingNote: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(RibbonType.ui(16))
            .foregroundStyle(Palette.text)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, RibbonShape.textInset)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tile()
    }
}

/// A row with a control under its title — a slider, a segmented choice —
/// and room for the control to be as wide as the tile.
struct SettingControl<Control: View>: View {
    var title: String
    var subtitle: String?
    var control: Control

    init(_ title: String, subtitle: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.subtitle = subtitle
        self.control = control()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            RowText(title: title, subtitle: subtitle)
            control
        }
        .padding(.horizontal, RibbonShape.textInset)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tile()
    }
}

/// One of several: a row that is chosen or not, with a ribbon laid into
/// it from its top edge when it is (A67) — the place kept, as a ribbon
/// keeps a place in a book. The group is the radio; each row reports its
/// state, so the ribbon is never the only signal (§11).
///
/// A version's row can carry a specimen: the verse you are at, in that
/// version's words, so a version is chosen by reading it (S20).
struct SettingChoice: View {
    var title: String
    var subtitle: String?
    var specimen: String?
    var specimenFace: PageFace
    var specimenWeight: Int
    var chosen: Bool
    var action: () -> Void

    init(
        _ title: String, subtitle: String? = nil, specimen: String? = nil,
        specimenFace: PageFace = PageFaces.literata, specimenWeight: Int = 400,
        chosen: Bool, action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.specimen = specimen
        self.specimenFace = specimenFace
        self.specimenWeight = specimenWeight
        self.chosen = chosen
        self.action = action
    }

    private static let ribbonWidth: CGFloat = 10

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RowText(
                    title: title, subtitle: subtitle, specimen: specimen,
                    specimenFace: specimenFace, specimenWeight: specimenWeight)
                Spacer(minLength: 8)
                // The ribbon's column, kept clear on every row, chosen or
                // not, so no line of text runs under a ribbon and nothing
                // reflows when the choice moves.
                Color.clear
                    .frame(width: Self.ribbonWidth, height: 0)
            }
            .padding(.horizontal, RibbonShape.textInset)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: subtitle == nil ? RibbonShape.rowHeight : RibbonShape.tallRowHeight, alignment: .leading)
            // From the tile's top edge, over the column kept for it, its
            // right edge where the text's margin is.
            .overlay(alignment: .topTrailing) {
                ChoiceRibbon(laid: chosen, width: Self.ribbonWidth)
                    .padding(.trailing, RibbonShape.textInset)
            }
            .contentShape(Rectangle())
            .tile()
        }
        .buttonStyle(.pressable)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(chosen ? [.isSelected] : [])
    }
}

/// A row on the menu that leads somewhere: the same tile, the ivory title,
/// and a chevron — the menu's own MenuRow, now on paper.
struct MenuTile: View {
    var title: String
    var subtitle: String?
    var quiet = false
    var action: () -> Void

    init(_ title: String, subtitle: String? = nil, quiet: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.quiet = quiet
        self.action = action
    }

    var body: some View {
        SettingRow(title, subtitle: subtitle, chevron: !quiet, action: action)
    }
}

// MARK: - A screen (ledger A29, I48)

/// A pushed page: its title, a line under it, and the content on the
/// ground, with the round way back at the foot, where the thumb is.
struct RibbonScreen<Content: View>: View {
    var title: String
    var lede: String?
    var onBack: (() -> Void)?
    var content: Content

    init(title: String, lede: String? = nil, onBack: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.lede = lede
        self.onBack = onBack
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(RibbonType.displayMedium(40))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let lede {
                    Text(lede)
                        .font(RibbonType.ui(18))
                        .foregroundStyle(PageInk.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                }
                content
                    .padding(.top, 24)
            }
            // As wide as the column whatever is in it (I45).
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, RibbonShape.screenMargin)
            .padding(.top, 24)
            .padding(.bottom, 24)
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .clearOfTheClock()
        .wayBack(onBack)
        .room()
        .toolbar(.hidden, for: .navigationBar)
    }
}

extension View {
    /// A page that scrolls goes under the clock without being read through
    /// it: the ground, up to where the page begins.
    func clearOfTheClock() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: 0).background(Palette.ground, ignoresSafeAreaEdges: .top)
        }
    }

    /// The round way back at the foot of a page, and the page going into the
    /// dark before it reaches it.
    @ViewBuilder
    func wayBack(_ action: (() -> Void)?, label: String = Copy.back) -> some View {
        if let action {
            safeAreaInset(edge: .bottom, alignment: .leading, spacing: 0) {
                RoundControl(symbol: "chevron.left", label: label, action: action)
                    .padding(.leading, PageInk.margin)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        LinearGradient(
                            stops: [
                                .init(color: Palette.ground.opacity(0), location: 0),
                                .init(color: Palette.ground, location: 0.28),
                            ],
                            startPoint: .top, endPoint: .bottom)
                            .padding(.top, -28)
                            .ignoresSafeArea(edges: .bottom)
                            .allowsHitTesting(false)
                    }
            }
        } else {
            self
        }
    }
}
