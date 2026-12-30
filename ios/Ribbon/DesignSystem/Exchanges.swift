import SwiftUI
import RibbonCore

// The pieces that anything said over the page is made of (A77): a bubble in
// its speaker's ink, a tile to answer with, and the line to write in.

/// What somebody said, in their own colour, with one corner square to them.
struct SaidBubble<Content: View>: View {
    var ink: Ink
    var mine = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .foregroundStyle(BookCloth.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(ink.color, in: UnevenRoundedRectangle(
                topLeadingRadius: mine ? RibbonShape.medium : 4, bottomLeadingRadius: RibbonShape.medium,
                bottomTrailingRadius: RibbonShape.medium, topTrailingRadius: mine ? 4 : RibbonShape.medium,
                style: .continuous))
            .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
            .padding(mine ? .leading : .trailing, 32)
    }
}

/// A voice note inside a bubble: play it, or read what it says.
struct SpokenNote: View {
    @Environment(AppModel.self) private var model
    let note: Note
    @State private var player = VoicePlayer()
    @State private var url: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    if player.isPlaying { player.pause() }
                    else if player.progress > 0, player.progress < 1 { player.resume() }
                    else if let url { player.play(url: url) }
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.text)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(BookCloth.ink))
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(Copy.playTheVoiceNote)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(BookCloth.ink.opacity(0.2))
                        Capsule().fill(BookCloth.ink).frame(width: proxy.size.width * player.progress)
                    }
                }
                .frame(height: 6)
            }
            if let words = note.transcript, !words.isEmpty {
                Text(words).font(RibbonType.ui(18)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .task { if let path = note.audioPath { url = await model.store.audioFileURL(path) } }
        .onDisappear { player.stop() }
    }
}

/// One of the three small answers under something.
struct AnswerTile<Mark: View>: View {
    var title: String
    var on = false
    var action: () -> Void
    @ViewBuilder var mark: Mark

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                mark.frame(height: 28)
                Text(title)
                    .font(RibbonType.uiMedium(16))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(on ? BookCloth.ink : Palette.text)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background(
                on ? Palette.text : PageInk.field,
                in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .animation(RibbonMotion.touched, value: on)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}

/// "Me too": one disc, half of it theirs and half of it yours. Yours is an
/// outline until you say it.
struct MeTooDisc: View {
    var theirs: Ink
    var yours: Ink
    var said: Bool

    var body: some View {
        ZStack {
            Circle().trim(from: 0.25, to: 0.75).fill(theirs.color)
            if said {
                Circle().trim(from: 0.25, to: 0.75).fill(yours.color).rotationEffect(.degrees(180))
            } else {
                Circle().trim(from: 0.25, to: 0.75)
                    .stroke(yours.color, lineWidth: 2)
                    .rotationEffect(.degrees(180))
            }
        }
        .frame(width: 26, height: 26)
        .animation(RibbonMotion.settle, value: said)
        .accessibilityHidden(true)
    }
}

/// Where a reply is written: a line that grows, and the way to send it.
struct ReplyField: View {
    var prompt: String
    var focus: FocusState<Bool>.Binding
    var onSend: (String) -> Void
    @State private var text = ""

    var body: some View {
        let ready = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        HStack(alignment: .bottom, spacing: 8) {
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(PageInk.muted), axis: .vertical)
                .font(RibbonType.ui(18))
                .foregroundStyle(Palette.text)
                .lineLimit(1...6)
                .focused(focus)
                .frame(minHeight: 44)
                .onChange(of: text) { _, said in
                    if said.count > Exchanges.longest { text = String(said.prefix(Exchanges.longest)) }
                }
            Button {
                onSend(text)
                text = ""
                focus.wrappedValue = false
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(BookCloth.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(ready ? Palette.chartreuse : PageInk.muted.opacity(0.4)))
            }
            .buttonStyle(.pressable)
            .disabled(!ready)
            .accessibilityLabel(Copy.sendReply)
        }
        .padding(.leading, 16)
        .padding(6)
        .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.medium, style: .continuous))
    }
}

/// A box for a line or two: a prayer, or what goes with a word.
struct SayingBox: View {
    @Binding var text: String
    var prompt: String
    var focus: FocusState<Bool>.Binding

    var body: some View {
        TextField("", text: $text, prompt: Text(prompt).foregroundStyle(PageInk.muted), axis: .vertical)
            .font(RibbonType.ui(18))
            .foregroundStyle(Palette.text)
            .lineLimit(3...8)
            .focused(focus)
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.medium, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture { focus.wrappedValue = true }
            .onChange(of: text) { _, said in
                if said.count > Exchanges.longest { text = String(said.prefix(Exchanges.longest)) }
            }
    }
}

/// A word of the Bible's own, large, with how to say it.
struct WordSpecimen: View {
    var word: GivenWord
    var size: CGFloat = 56
    var ink: Color = BookCloth.ink
    var quiet: Color = BookCloth.quiet

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(word.text)
                .font(RibbonType.original(size, hebrew: word.isHebrew))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.vertical, word.isHebrew ? 6 : 0)
            Text(word.translit)
                .font(RibbonType.scriptureItalic(22))
                .foregroundStyle(ink)
            if let said = word.rendering ?? word.meaning, !said.isEmpty {
                Text(said)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(quiet)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.originalWordSpoken(word.translit, word.rendering ?? word.meaning ?? "", ""))
    }
}

/// The sheet every one of these stands in.
extension View {
    func exchangeSheet(_ detents: Set<PresentationDetent> = [.medium, .large]) -> some View {
        scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .room()
            .presentationBackground(Palette.ground)
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
    }
}
