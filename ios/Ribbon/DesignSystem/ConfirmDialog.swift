import SwiftUI

// A question with its answers (ledger A35). Ribbon's own, not the system's:
// the words §6.8 and §6.1 specify are Ribbon's, and a system sheet can only
// carry the platform's. A plate at the foot of the dimmed page (I48), the
// question in Literata, and the answers as plates under it.
// A question that changes — "Leave this room?" becoming "Leave your notes
// behind?" — cross-fades in place rather than stacking a second sheet.

struct ConfirmChoice: Identifiable {
    var id: String { title }
    var title: String
    var destructive = false
    var action: () -> Void

    init(_ title: String, destructive: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.destructive = destructive
        self.action = action
    }
}

struct ConfirmState: Equatable {
    var question: String
    var choices: [ConfirmChoice]

    static func == (lhs: ConfirmState, rhs: ConfirmState) -> Bool {
        lhs.question == rhs.question && lhs.choices.map(\.title) == rhs.choices.map(\.title)
    }
}

extension View {
    /// Present the question when the state is non-nil. Tapping outside, or
    /// the quiet way out, sets it to nil.
    func confirm(_ state: Binding<ConfirmState?>, dismissTitle: String = Copy.stay) -> some View {
        modifier(ConfirmModifier(state: state, dismissTitle: dismissTitle))
    }
}

private struct ConfirmModifier: ViewModifier {
    @Binding var state: ConfirmState?
    var dismissTitle: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The last state, held so the card can leave still reading it.
    @State private var held: ConfirmState?

    func body(content: Content) -> some View {
        content
            .overlay {
                ZStack(alignment: .bottom) {
                    if state != nil, let shown = state ?? held {
                        Palette.ground.opacity(0.6)
                            .ignoresSafeArea()
                            .transition(.opacity)
                            .onTapGesture { state = nil }
                            .accessibilityHidden(true)
                        ConfirmCard(state: shown, dismissTitle: dismissTitle) { choice in
                            state = nil
                            choice?.action()
                        }
                        // A screen reader stays on the question until it
                        // is answered, as a finger does.
                        .accessibilityAddTraits(.isModal)
                        // It comes up from the foot, where the thumb is;
                        // under reduce motion it only fades, and the question
                        // still cross-fades in place (§11).
                        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.move(edge: .bottom))
                    }
                }
                .animation(RibbonMotion.settle(still: reduceMotion), value: state == nil)
                .animation(RibbonMotion.settle, value: state?.question)
            }
            .onChange(of: state, initial: true) { _, now in
                if let now { held = now }
            }
    }
}

private struct ConfirmCard: View {
    let state: ConfirmState
    let dismissTitle: String
    var onChoose: (ConfirmChoice?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(state.question)
                .font(RibbonType.displayMedium(24))
                .foregroundStyle(Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
                .contentTransition(.opacity)
                .accessibilityAddTraits(.isHeader)
            ForEach(state.choices) { choice in
                // One thing offered is the plate; one among several, or one
                // that takes something away, is only its outline.
                if state.choices.count == 1, !choice.destructive {
                    Bookplate(title: choice.title) { onChoose(choice) }
                } else {
                    OutlinePlate(title: choice.title, destructive: choice.destructive) { onChoose(choice) }
                }
            }
            PlainPlate(title: dismissTitle) { onChoose(nil) }
        }
        .padding(.horizontal, PageInk.margin)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .readableColumn()
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                .fill(PageInk.raised)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}
