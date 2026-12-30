import SwiftUI
import RibbonCore

// A mark or a note, tapped (A77): the verse, who left it, what they said and
// what was said back, and the three small answers: me too, talk about this
// later, and the words underneath.

enum Marked: Identifiable, Hashable {
    case mark(Highlight)
    case note(Note)

    var id: UUID {
        switch self {
        case .mark(let mark): mark.id
        case .note(let note): note.id
        }
    }
    var author: UUID {
        switch self {
        case .mark(let mark): mark.authorID
        case .note(let note): note.authorID
        }
    }
    var range: VerseRange {
        switch self {
        case .mark(let mark): mark.range
        case .note(let note):
            VerseRange(
                bookID: note.verse.bookID, chapter: note.verse.chapter,
                startVerse: note.verse.verse, endVerse: note.verse.verse)
        }
    }
}

struct MarkSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room
    let reading: Reading
    let marked: Marked
    /// The words underneath the verse; nil where there is no way to them.
    var onOriginal: (() -> Void)?

    @FocusState private var replying: Bool

    var body: some View {
        let mine = marked.author == model.me?.id
        let name = model.otherName(marked.author)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(marked.range.formatted)
                    .font(RibbonType.displayMedium(28))
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 32)
                if let quote = model.quote(marked.range, room: room) {
                    Text(quote)
                        .font(RibbonType.scripture(20))
                        .lineSpacing(5)
                        .foregroundStyle(Palette.text)
                        .lineLimit(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                }
                HStack(spacing: 12) {
                    LogoRibbon().fill(ink.color).frame(width: 14, height: 32)
                    Text(line(name))
                        .font(RibbonType.ui(18))
                        .foregroundStyle(PageInk.muted)
                }
                .padding(.top, 20)
                .accessibilityElement(children: .combine)

                Conversation(room: room, marked: marked)
                    .padding(.top, 12)

                if model.mayExchange(in: room) {
                    ReplyField(prompt: Copy.replyPrompt(name), focus: $replying) { said in
                        withAnimation(RibbonMotion.settle) {
                            _ = model.say(.reply, in: room, reading: reading, about: marked.id, body: said)
                        }
                    }
                    .padding(.top, 16)
                }
                Answers(room: room, reading: reading, marked: marked) {
                    if let onOriginal {
                        AnswerTile(title: Copy.originalTile(greek: !isHebrew)) {
                            dismiss()
                            onOriginal()
                        } mark: {
                            Text(isHebrew ? "א" : "α").font(RibbonType.original(26, hebrew: isHebrew))
                        }
                    }
                }
                .padding(.top, 12)

                if mine, !room.isPaused {
                    OutlinePlate(title: removal, destructive: true) {
                        switch marked {
                        case .mark(let mark): model.removeHighlight(mark)
                        case .note(let note): model.takeBack(note)
                        }
                        dismiss()
                    }
                    .padding(.top, 24)
                }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .exchangeSheet([.fraction(0.72), .large])
    }

    private var isHebrew: Bool {
        Bible.books.firstIndex { $0.id == marked.range.bookID }.map { $0 < 39 } ?? true
    }
    private var ink: Ink {
        if case .mark(let mark) = marked { return mark.ink }
        return model.ribbonInk(of: marked.author, in: room)
    }
    private func line(_ name: String?) -> String {
        if case .mark = marked { return Copy.markedByLine(name) }
        return Copy.wroteByLine(name)
    }
    private var removal: String {
        if case .mark = marked { return Copy.removeHighlight }
        return Copy.removeNote
    }
}

/// What was said, and what was said back, each in its speaker's colour.
struct Conversation: View {
    @Environment(AppModel.self) private var model
    let room: Room
    let marked: Marked
    var showsNote = true

    var body: some View {
        let all = model.exchanges(in: room)
        let meToo = Exchanges.meToo(about: marked.id, in: all).map { model.otherName($0) ?? Copy.you }
        VStack(alignment: .leading, spacing: 10) {
            if showsNote, case .note(let note) = marked {
                SaidBubble(ink: model.ribbonInk(of: note.authorID, in: room), mine: note.authorID == model.me?.id) {
                    if note.kind == .voice {
                        SpokenNote(note: note)
                    } else {
                        Text(note.body ?? "").font(RibbonType.ui(18)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            ForEach(Exchanges.replies(to: marked.id, in: all)) { reply in
                let mine = reply.personID == model.me?.id
                SaidBubble(ink: model.ribbonInk(of: reply.personID, in: room), mine: mine) {
                    VStack(alignment: .leading, spacing: 2) {
                        if !mine, model.inkIsIdentity(in: room) {
                            Text(model.otherName(reply.personID) ?? "").font(RibbonType.uiMedium(16))
                        }
                        Text(reply.body ?? "").font(RibbonType.ui(18)).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .contextMenu {
                    if mine { Button(Copy.takeBackReply, role: .destructive) { model.takeBack(reply) } }
                }
                .transition(.opacity)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(model.otherName(reply.personID) ?? Copy.you): \(reply.body ?? "")")
            }
            if !meToo.isEmpty {
                Text(Copy.saidMeToo(meToo))
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
            }
        }
    }
}

/// The row of small answers. Me too is for somebody else's; your own is
/// yours already.
struct Answers<More: View>: View {
    @Environment(AppModel.self) private var model
    let room: Room
    let reading: Reading
    let marked: Marked
    @ViewBuilder var more: More

    var body: some View {
        let all = model.exchanges(in: room)
        let may = model.mayExchange(in: room)
        HStack(spacing: 8) {
            if may, let me = model.me, marked.author != me.id {
                let said = Exchanges.mine(.meToo, about: marked.id, by: me.id, in: all) != nil
                AnswerTile(title: Copy.meToo, on: said) {
                    Haptics.shared.ribbonFarEnough()
                    model.toggle(.meToo, about: marked.id, in: room, reading: reading)
                } mark: {
                    MeTooDisc(
                        theirs: model.ribbonInk(of: marked.author, in: room),
                        yours: model.ribbonInk(of: me.id, in: room), said: said)
                }
            }
            if may {
                let on = Exchanges.isToTalkAbout(marked.id, in: all)
                AnswerTile(title: on ? Copy.onYourList : Copy.talkLater, on: on) {
                    model.toggleTalkLater(about: marked.id, in: room, reading: reading)
                } mark: {
                    Image(systemName: on ? "checkmark" : "bubble.left.and.bubble.right")
                        .font(.system(size: 20, weight: .medium))
                }
            }
            more
        }
    }
}
