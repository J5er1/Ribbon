import SwiftUI
import RibbonCore

// Taking turns reading aloud (A80). People split a chapter in their own way,
// so there are four ways to, and each is shown on this chapter before it is
// chosen. What is being read stays bright and the rest of the page steps
// back; when a turn is passed, the page goes to the next one on every phone
// that is in it. One phone between two people works just as well.

// MARK: - How to share it out

extension ScriptureChapter: @retroactive Identifiable {
    public var id: Int { n }
}

struct TurnsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room
    let bookID: String
    let chapter: ScriptureChapter
    var onStart: (ReadingTurns) -> Void

    @AppStorage("turnSplit") private var split = TurnSplit.part
    /// In the order they read. Whoever is first opens.
    @State private var people: [UUID] = []
    @State private var first: UUID?

    private var everyone: [UUID] { model.members(of: room).map(\.personID) }
    private var starter: Int { people.firstIndex { $0 == first } ?? 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.takeTurns)
                    .font(RibbonType.displayMedium(28))
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 36)
                Text(Copy.howToShare(heading(chapter.n)))
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
                    .padding(.top, 8)

                VStack(spacing: 0) {
                    ForEach(TurnSplit.allCases, id: \.self) { one in
                        SplitRow(
                            title: Copy.turnSplit(one), detail: detail(one),
                            strip: strip(one), chosen: one == split
                        ) {
                            withAnimation(RibbonMotion.arrive) { split = one }
                        }
                    }
                }
                .padding(.top, 20)

                // Two people are always the two of you.
                if everyone.count > 2 {
                    section(Copy.whosReading)
                    PeopleRow(people: everyone, room: room, chosen: Set(people)) { id in
                        withAnimation(RibbonMotion.arrive) { toggle(id) }
                    }
                }
                section(Copy.whoReadsFirst)
                PeopleRow(people: people, room: room, chosen: first.map { [$0] } ?? [], dims: false) { id in
                    withAnimation(RibbonMotion.arrive) { first = id }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 24)
        }
        // Always in reach, however many people there are to choose from.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Bookplate(title: Copy.startReading, ready: people.count > 1) {
                guard let turns = ReadingTurns(
                    of: chapter, in: bookID, by: split, people: people, from: starter) else { return }
                dismiss()
                onStart(turns)
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(Palette.ground, ignoresSafeAreaEdges: .bottom)
        }
        .exchangeSheet([.large])
        .onAppear {
            guard people.isEmpty, let me = model.me?.id else { return }
            // Whoever is in the book now, or else the first of the others.
            let here = Set(model.presentPeople.map(\.id))
            let others = everyone.filter { $0 != me }
            let with = others.filter(here.contains)
            people = [me] + (with.isEmpty ? Array(others.prefix(1)) : with)
            first = me
        }
    }

    private func section(_ title: String) -> some View {
        Text(title)
            .font(RibbonType.uiMedium(18))
            .foregroundStyle(Palette.text)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 28)
            .padding(.bottom, 12)
    }

    private func toggle(_ id: UUID) {
        if let place = people.firstIndex(of: id) {
            people.remove(at: place)
            if first == id { first = people.first }
        } else {
            // The order of the group, whatever order they were tapped in.
            people = everyone.filter { $0 == id || people.contains($0) }
            if first == nil { first = id }
        }
    }

    private func heading(_ n: Int) -> String { Bible.book(id: bookID)?.chapterHeading(n) ?? "" }

    private func cut(_ one: TurnSplit) -> [Turn] {
        Turns.cut(chapter, by: one, readers: people.count, from: starter)
    }

    /// What it means for this chapter and these people.
    private func detail(_ one: TurnSplit) -> String {
        let turns = cut(one)
        guard people.count > 1, !turns.isEmpty else { return "" }
        switch one {
        case .part:
            guard turns.count <= 3 else { return Copy.partEach(turns.count) }
            return Copy.shared(turns.map { (name($0.reader), $0.verses) })
        case .passage:
            return Copy.passageEach(turns.count)
        case .verse:
            return Copy.verseEach
        case .chapter:
            let next = chapter.n + 1
            guard next <= (Bible.book(id: bookID)?.chapterCount ?? 0) else {
                return Copy.reads(name(starter), heading(chapter.n))
            }
            return Copy.reads(name(starter), heading(chapter.n)) + ", "
                + Copy.thenReads(name((starter + 1) % people.count), heading(next))
        }
    }

    private func name(_ reader: Int) -> String? { model.otherName(people[reader]) }

    /// The chapter drawn as a line, each piece in its reader's ink.
    private func strip(_ one: TurnSplit) -> [TurnStrip.Piece] {
        guard !people.isEmpty else { return [] }
        let lengths = chapter.ownTexts().mapValues(\.count)
        return cut(one).map { turn in
            TurnStrip.Piece(
                size: CGFloat(turn.verses.reduce(0) { $0 + (lengths[$1] ?? 0) }),
                ink: model.ribbonInk(of: people[turn.reader], in: room).color)
        }
    }
}

/// One way to split it, chosen by the ribbon that falls on it.
private struct SplitRow: View {
    var title: String
    var detail: String
    var strip: [TurnStrip.Piece]
    var chosen: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                // The words keep clear of the ribbon; the strip under it
                // goes the whole width.
                Group {
                    Text(title)
                        .font(RibbonType.uiMedium(18))
                        .foregroundStyle(Palette.text)
                    Text(detail)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(PageInk.muted)
                        .padding(.top, 2)
                }
                .padding(.trailing, 28)
                TurnStrip(pieces: strip)
                    .opacity(chosen ? 1 : 0.45)
                    .padding(.top, 12)
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topTrailing) { ChoiceRibbon(laid: chosen) }
            .overlay(alignment: .bottom) { HairlineRule() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(detail)")
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
    }
}

private struct TurnStrip: View {
    struct Piece {
        var size: CGFloat
        var ink: Color
    }
    var pieces: [Piece]

    var body: some View {
        Canvas { context, size in
            let gap: CGFloat = pieces.count > 24 ? 1 : 3
            let total = max(1, pieces.reduce(0) { $0 + $1.size })
            let room = size.width - gap * CGFloat(max(0, pieces.count - 1))
            var x: CGFloat = 0
            for piece in pieces {
                let width = max(1, room * piece.size / total)
                let rect = CGRect(x: x, y: 0, width: width, height: size.height)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: min(4, width / 2), style: .continuous),
                    with: .color(piece.ink))
                x += width + gap
            }
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }
}

/// People as discs of their own ink, a name under each.
private struct PeopleRow: View {
    @Environment(AppModel.self) private var model
    var people: [UUID]
    let room: Room
    var chosen: Set<UUID>
    /// Whoever is not reading steps back; whoever is not first does not.
    var dims = true
    var onTap: (UUID) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 16) {
                ForEach(people, id: \.self) { id in
                    let on = chosen.contains(id)
                    Button { onTap(id) } label: {
                        VStack(spacing: 6) {
                            ReaderDisc(id: id, room: room)
                                .opacity(on || !dims ? 1 : 0.35)
                                .overlay {
                                    Circle()
                                        .strokeBorder(Palette.text, lineWidth: 2)
                                        .padding(-5)
                                        .opacity(on ? 1 : 0)
                                }
                                .padding(5)
                            Text(model.otherName(id) ?? Copy.you)
                                .font(RibbonType.ui(16))
                                .foregroundStyle(on ? Palette.text : PageInk.muted)
                                .lineLimit(1)
                        }
                        .frame(minWidth: 64)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityAddTraits(on ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, PageInk.margin)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        // Off the edge of the screen, not cut at the margin.
        .padding(.horizontal, -PageInk.margin)
    }
}

private struct ReaderDisc: View {
    @Environment(AppModel.self) private var model
    let id: UUID
    let room: Room

    var body: some View {
        Text(String((model.person(id)?.name ?? "").prefix(1)).uppercased())
            .font(RibbonType.displayMedium(20))
            .foregroundStyle(BookCloth.ink)
            .frame(width: 48, height: 48)
            .background(Circle().fill(model.ribbonInk(of: id, in: room).color))
            .accessibilityHidden(true)
    }
}

// MARK: - The foot of the page, while it is read

/// Who you share the page with, and the way out of it (A82).
struct TogetherBar: View {
    @Environment(AppModel.self) private var model
    let room: Room
    let person: UUID
    /// They have this book open. When they have not, the page waits.
    var isHere: Bool
    var onAlone: () -> Void

    var body: some View {
        let name = model.otherName(person) ?? Copy.someone
        HStack(spacing: 10) {
            Circle()
                .fill(model.ribbonInk(of: person, in: room).color)
                .frame(width: 12, height: 12)
                .opacity(isHere ? 1 : 0.4)
                .accessibilityHidden(true)
            Text(isHere ? Copy.withThem(name) : Copy.isAway(name))
                .font(RibbonType.uiMedium(17))
                .foregroundStyle(isHere ? Palette.text : PageInk.muted)
                .lineLimit(1)
                .contentTransition(.opacity)
            Spacer(minLength: 8)
            Button(action: onAlone) {
                Text(Copy.readOnMyOwn)
                    .font(RibbonType.uiMedium(17))
                    .foregroundStyle(PageInk.muted)
                    .fixedSize()
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
        }
        .padding(.horizontal, 18)
        .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.group, style: .continuous))
        .frame(maxWidth: 400)
        .padding(.horizontal, PageInk.margin)
        .animation(RibbonMotion.arrive, value: isHere)
    }
}

struct TurnsBar: View {
    @Environment(AppModel.self) private var model
    let room: Room
    let turns: ReadingTurns
    /// Whoever is reading has this open on a phone of their own, so the turn
    /// is theirs to pass. When they have not, anybody can.
    var readerIsHere: Bool
    /// The next chapter's name, when there is one.
    var next: String?
    var onPass: () -> Void
    var onNext: () -> Void
    var onStop: () -> Void

    private var mine: Bool { turns.reader == model.me?.id }

    var body: some View {
        HStack(spacing: 8) {
            if let reader = turns.reader {
                ReaderDisc(id: reader, room: room)
                    .id(reader)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(RibbonType.uiMedium(17))
                    .foregroundStyle(Palette.text)
                Text(detail)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.leading, turns.reader == nil ? 12 : 4)
            .frame(minWidth: 92, maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if turns.turn == nil {
                if let next { plate(Copy.readChapter(next), short: Copy.nextShort, action: onNext) }
            } else if mine || !readerIsHere {
                plate(passLabel, short: turns.isLast ? Copy.finishTurns : Copy.passShort, action: onPass)
            }
            Button(action: onStop) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(PageInk.muted)
                    .frame(width: 44, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(Copy.stopTurns)
        }
        .padding(8)
        .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.group, style: .continuous))
        .padding(.horizontal, 16)
        .readableColumn()
    }

    private var title: String {
        guard let reader = turns.reader else { return Copy.chapterRead }
        return mine ? Copy.yourTurn : Copy.isReadingAloud(model.otherName(reader) ?? Copy.someone)
    }

    private var detail: String {
        guard let turn = turns.turn else {
            return Bible.book(id: turns.bookID)?.chapterHeading(turns.chapter) ?? ""
        }
        return Copy.turnVerses(turn.verses)
    }

    private var passLabel: String {
        // A chapter each goes straight on to the next person's chapter.
        if turns.isLast, turns.split != .chapter || next == nil { return Copy.finishTurns }
        guard let name = model.otherName(turns.nextReader) else { return Copy.myTurn }
        return Copy.passTo(name)
    }

    private func plate(_ title: String, short: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                Text(title)
                Text(short)
            }
            .lineLimit(1)
            .font(RibbonType.displayMedium(17))
            .foregroundStyle(BookCloth.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            .background(Palette.text, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
        }
        .buttonStyle(.pressable)
        .layoutPriority(1)
        .accessibilityLabel(title)
    }
}
