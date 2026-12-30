import SwiftUI
import RibbonCore

// Catch up (A77): what the others left while you were away, one at a time,
// each on a cloth of the ink it was left in. Read it, answer it if you like,
// and go on. A row of ribbons at the top says how much is left, and it is
// never a number.

struct CatchUpScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room
    var onOpen: (Reading, ReadingPlace?) -> Void

    /// What there was when it was opened. Being seen takes a thing off the
    /// list everywhere else, and must not take it out from under you here.
    @State private var left: [LeftForYou]
    @State private var at = 0
    @State private var replying = false
    @FocusState private var focused: Bool

    init(room: Room, left: [LeftForYou], onOpen: @escaping (Reading, ReadingPlace?) -> Void) {
        self.room = room
        self.onOpen = onOpen
        _left = State(initialValue: left)
    }

    var body: some View {
        GeometryReader { outer in
            let one = left[min(at, left.count - 1)]
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        head(one, safeTop: outer.safeAreaInsets.top)
                        under(one)
                            .padding(.horizontal, PageInk.margin)
                            .padding(.top, 20)
                            .padding(.bottom, 24)
                            .readableColumn()
                    }
                    // One goes before the next comes: no two on the page.
                    .id(one.id)
                    .transition(.asymmetric(
                        insertion: .opacity.animation(RibbonMotion.arrive.delay(0.18)),
                        removal: .opacity.animation(.easeOut(duration: 0.15))))
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .ignoresSafeArea(edges: .top)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [Palette.ground.opacity(0), Palette.ground], startPoint: .top, endPoint: .bottom)
                        .frame(height: 28)
                        .allowsHitTesting(false)
                }
                if !focused {
                    Bookplate(title: at + 1 < left.count ? Copy.nextOne : Copy.done) { goOn() }
                        .padding(.horizontal, PageInk.margin)
                        .padding(.vertical, 12)
                        .readableColumn()
                }
            }
        }
        .room()
        .clock(overLight: true)
        .onAppear { seen() }
        .onChange(of: at) { _, _ in seen() }
    }

    private func goOn() {
        guard at + 1 < left.count else { return dismiss() }
        replying = false
        withAnimation { at += 1 }
    }

    /// Having it in front of you is having had it.
    private func seen() {
        guard left.indices.contains(at) else { return }
        if case .note(let note, _) = left[at] { model.markFound(note) }
        // A note goes by whether it was found, so only the rest move the
        // day on; and never past something still to come.
        if case .note = left[at] {} else { model.caughtUp(in: room, through: left[at].at) }
    }

    // MARK: The cloth

    private func head(_ one: LeftForYou, safeTop: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                RoundControl(symbol: "xmark", label: Copy.closeCatchUp, tone: .cloth) { dismiss() }
                HStack(alignment: .top, spacing: 5) {
                    ForEach(Array(left.prefix(12).enumerated()), id: \.element.id) { index, _ in
                        LogoRibbon()
                            .fill(BookCloth.ink.opacity(index <= at ? 1 : 0.22))
                            .frame(width: 9, height: index == at ? 28 : 20)
                    }
                }
                .frame(height: 28, alignment: .top)
                .animation(RibbonMotion.settle, value: at)
                .accessibilityHidden(true)
                Spacer(minLength: 8)
                if let place = place(one) {
                    Text(place).font(RibbonType.uiMedium(18))
                }
            }
            .padding(.top, safeTop + 8)
            Text(title(one))
                .font(RibbonType.ui(18))
                .foregroundStyle(BookCloth.quiet)
                .padding(.top, 36)
                .accessibilityAddTraits(.isHeader)
            Group {
                switch one {
                case .word(let given):
                    if let word = given.word { WordSpecimen(word: word, size: 72) }
                case .prayer(let prayer):
                    Text(prayer.body ?? "").font(RibbonType.displayMedium(28)).lineSpacing(4)
                default:
                    if let range = range(one), let quote = model.quote(range, room: room) {
                        Text(quote).font(RibbonType.scripture(quote.count > 150 ? 22 : 28)).lineSpacing(quote.count > 150 ? 4 : 6)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .foregroundStyle(BookCloth.ink)
        .padding(.horizontal, PageInk.margin)
        .readableColumn()
        .cloth(ink(one).color)
    }

    // MARK: Under it

    @ViewBuilder
    private func under(_ one: LeftForYou) -> some View {
        let reading = reading(one)
        VStack(alignment: .leading, spacing: 16) {
            switch one {
            case .note, .mark:
                if let marked = marked(one), let reading {
                    Conversation(room: room, marked: marked)
                    answering(marked, reading)
                }
            case .reply(let reply):
                if let about = model.marked(reply.about), let reading {
                    Conversation(room: room, marked: about)
                    answering(about, reading)
                } else {
                    SaidBubble(ink: ink(one)) { Text(reply.body ?? "").font(RibbonType.ui(18)) }
                }
            case .word(let given):
                if let body = given.body {
                    SaidBubble(ink: ink(one)) {
                        Text(body).font(RibbonType.ui(18)).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let word = given.word {
                    HStack(spacing: 8) {
                        AnswerTile(title: Copy.hearIt) { WordVoice.shared.say(word) } mark: {
                            Image(systemName: "speaker.wave.2").font(.system(size: 20, weight: .medium))
                        }
                    }
                }
            case .prayer(let prayer):
                PrayedPlate(room: room, prayer: prayer)
            }
            if let reading, let verse = verse(one) {
                Button {
                    dismiss()
                    onOpen(reading, .verse(verse))
                } label: { PageRow(Copy.openItInTheBook, detail: verse.formatted) }
                    .buttonStyle(.pressable)
            }
        }
    }

    @ViewBuilder
    private func answering(_ marked: Marked, _ reading: Reading) -> some View {
        if replying {
            ReplyField(prompt: Copy.replyPrompt(model.otherName(marked.author)), focus: $focused) { said in
                withAnimation(RibbonMotion.settle) {
                    _ = model.say(.reply, in: room, reading: reading, about: marked.id, body: said)
                    replying = false
                }
            }
            .onAppear { focused = true }
        } else if model.mayExchange(in: room) {
            Answers(room: room, reading: reading, marked: marked) {
                AnswerTile(title: Copy.replyTile) { replying = true } mark: {
                    Image(systemName: "text.bubble").font(.system(size: 20, weight: .medium))
                }
            }
        }
    }

    // MARK: What it is

    private func marked(_ one: LeftForYou) -> Marked? {
        switch one {
        case .note(let note, _): .note(note)
        case .mark(let mark): .mark(mark)
        case .reply(let reply): model.marked(reply.about)
        case .word, .prayer: nil
        }
    }

    private func range(_ one: LeftForYou) -> VerseRange? {
        if case .note(_, let mark?) = one { return mark.range }
        return marked(one)?.range
    }

    private func verse(_ one: LeftForYou) -> VerseAddress? {
        if case .word(let given) = one { return given.verse }
        return range(one)?.start
    }

    private func place(_ one: LeftForYou) -> String? {
        if case .word(let given) = one { return given.verse?.formatted }
        return range(one)?.formatted
    }

    private func reading(_ one: LeftForYou) -> Reading? {
        let id: UUID? = switch one {
        case .note(let note, _): note.readingID
        case .mark(let mark): mark.readingID
        case .reply(let said), .word(let said), .prayer(let said): said.readingID
        }
        return id.flatMap { id in model.state.readings.first { $0.id == id } }
    }

    private func ink(_ one: LeftForYou) -> Ink {
        switch one {
        case .note(_, let mark?): mark.ink
        case .mark(let mark): mark.ink
        default: model.ribbonInk(of: one.personID, in: room)
        }
    }

    private func title(_ one: LeftForYou) -> String {
        let name = model.otherName(one.personID) ?? Copy.you
        return switch one {
        case .note(let note, _): note.kind == .voice ? Copy.leftYouAVoiceNote(name) : Copy.leftYouANote(name)
        case .mark: Copy.highlightedThis(name)
        case .reply: Copy.saidBack(name)
        case .word: Copy.gaveYouAWord(name)
        case .prayer: Copy.askedYouToPray(name)
        }
    }
}

extension AppModel {
    /// The mark or note something is about, if it is still here.
    func marked(_ id: UUID?) -> Marked? {
        guard let id else { return nil }
        if let note = state.notes.first(where: { $0.id == id }) { return .note(note) }
        return state.highlights.first { $0.id == id }.map { .mark($0) }
    }

    /// First names of everybody here but you.
    func others(in room: Room) -> [String] {
        members(of: room).filter { $0.personID != me?.id }
            .compactMap { person($0.personID).map { firstName($0.name) } }
    }
}
