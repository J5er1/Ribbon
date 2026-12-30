import SwiftUI
import RibbonCore

// Saved (I48): everything marked and everything written, yours and theirs,
// in this group's books. One of them is held up at the top, on a cloth of
// the ink it was marked in, and a tap brings another. Under it, all of
// them, latest first, to look through by words or by colour.

struct SavedScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let room: Room
    var onOpen: (Reading, ReadingPlace?) -> Void
    var onLight: (Bool) -> Void

    private enum Kind: Hashable { case all, highlights, notes, words, talk }

    @State private var kind = Kind.all
    @State private var ink: Ink?
    @State private var query = ""
    /// How many times another has been asked for.
    @State private var turned = 0
    @State private var clothHeight: CGFloat = 300

    var body: some View {
        let all = kept
        let marks = all.filter { if case .highlight = $0.what { true } else { false } }
        let nothing = all.isEmpty && Exchanges.words(in: model.exchanges(in: room)).isEmpty
        GeometryReader { outer in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if nothing {
                        nothingYet(safeTop: outer.safeAreaInsets.top)
                    } else {
                        if let featured = marks.isEmpty ? nil : marks[turned % marks.count],
                           case .highlight(let mark) = featured.what {
                            Featured(
                                mark: mark, reading: featured.reading, room: room,
                                safeTop: outer.safeAreaInsets.top,
                                more: marks.count > 1,
                                onAnother: { withAnimation(RibbonMotion.settle) { turned += 1 } },
                                onOpen: { onOpen(featured.reading, .verse(mark.range.start)) })
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { clothHeight = $0 }
                        } else {
                            Text(Copy.saved)
                                .font(RibbonType.displayMedium(40))
                                .foregroundStyle(Palette.text)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.horizontal, PageInk.margin)
                                .padding(.top, outer.safeAreaInsets.top + 24)
                                .readableColumn()
                        }
                        list(all)
                    }
                }
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .modifier(ClothUnderClock(
                clothHeight: marks.isEmpty && !nothing ? 0 : clothHeight, onLight: onLight))
            .ignoresSafeArea(edges: .top)
        }
#if DEBUG
        .onAppear {
            if SampleScene.asked == .words { kind = .words }
            if SampleScene.asked == .talk { kind = .talk }
        }
#endif
    }

    /// Before there is anything: what will be here, and the three ways it
    /// comes to be.
    private func nothingYet(safeTop: CGFloat) -> some View {
        let reading = model.openReading(in: room)
        let ink = model.me.map { model.ribbonInk(of: $0.id, in: room) } ?? .indigo
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.saved)
                    .font(RibbonType.uiMedium(18))
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, safeTop + 16)
                FirstLine(ink: ink)
                    .padding(.top, 28)
                Text(Copy.firstLineBody)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(BookCloth.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                if let reading {
                    Bookplate(title: Copy.openAt(model.myPosition(in: reading).chapterFormatted), tone: .cloth) {
                        onOpen(reading, nil)
                    }
                    .padding(.top, 28)
                }
            }
            .foregroundStyle(BookCloth.ink)
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 12)
            .readableColumn()
            .cloth(reading.map { BookCloth.color($0.bookID) } ?? Color(hex: "E8DBB9"))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { clothHeight = $0 }

            VStack(alignment: .leading, spacing: 0) {
                PageRow(Copy.howToHighlight, leads: false) {
                    LogoRibbon().fill(ink.color).frame(width: 15, height: 32).frame(width: 40)
                }
                PageRow(Copy.howToHebrew, leads: false) {
                    Text("א").font(RibbonType.original(26, hebrew: true)).foregroundStyle(Palette.text).frame(width: 40)
                }
                PageRow(Copy.howToNote, leads: false) {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(Palette.text)
                        .frame(width: 40)
                }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.top, 12)
            .readableColumn()
        }
    }

    // MARK: All of them

    private func list(_ all: [KeptThing]) -> some View {
        let words = query.trimmingCharacters(in: .whitespaces)
        let inks = Ink.allCases.filter { one in all.contains { $0.ink == one } }
        let shown = all.filter { thing in
            switch (kind, thing.what) {
            case (.highlights, .note), (.notes, .highlight): return false
            default: break
            }
            if let ink, inks.contains(ink), thing.ink != ink { return false }
            return words.count < 2 || matches(thing, words)
        }
        return VStack(alignment: .leading, spacing: 0) {
            SearchField(text: $query, prompt: Copy.searchSaved)
                .padding(.top, 20)
            ScrollViewReader { tabs in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    tab(Copy.all, .all)
                    tab(Copy.marks, .highlights)
                    tab(Copy.notesTitle, .notes)
                    if model.mayExchange(in: room) {
                        tab(Copy.words, .words)
                        if model.members(of: room).count > 1 { tab(Copy.toTalkAbout, .talk) }
                    }
                }
                .padding(.horizontal, PageInk.margin)
            }
            .onChange(of: kind, initial: true) { _, kind in
                withAnimation(RibbonMotion.handled(still: reduceMotion)) { tabs.scrollTo(kind, anchor: .center) }
            }
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -PageInk.margin)
            .padding(.top, 16)
            if kind == .words {
                KeptWords(room: room, query: words, onOpen: onOpen)
            } else if kind == .talk {
                ToTalkAbout(room: room, onOpen: onOpen)
            } else {
            if inks.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(inks, id: \.self) { one in
                            Button {
                                withAnimation(RibbonMotion.handled(still: reduceMotion)) { ink = ink == one ? nil : one }
                            } label: {
                                LogoRibbon()
                                    .fill(one.color.opacity(ink == nil || ink == one ? 1 : 0.35))
                                    .frame(width: 16, height: ink == one ? 40 : 28)
                                    .frame(width: 44, height: 48, alignment: .top)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel(Copy.onlyThis(one.displayName))
                            .accessibilityAddTraits(ink == one ? [.isSelected] : [])
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .padding(.leading, -14)
                .padding(.top, 20)
            }
            if shown.isEmpty {
                Text(words.count < 2 ? Copy.nothingInThis : Copy.nothingMatches)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
                    .padding(.top, 24)
            }
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(shown) { thing in
                    Button { onOpen(thing.reading, .verse(thing.verse)) } label: {
                        KeptRow(thing: thing, room: room)
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.top, 8)
            }
        }
        .padding(.horizontal, PageInk.margin)
        .readableColumn()
    }

    private func tab(_ title: String, _ one: Kind) -> some View {
        let on = kind == one
        return Button { withAnimation(RibbonMotion.touched) { kind = one } } label: {
            Text(title)
                .font(RibbonType.uiMedium(16))
                .foregroundStyle(on ? BookCloth.ink : Palette.text)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(on ? Palette.text : PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .id(one)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    private func matches(_ thing: KeptThing, _ words: String) -> Bool {
        if thing.place.localizedStandardContains(words) { return true }
        switch thing.what {
        case .highlight(let mark):
            return model.quote(mark.range, room: room)?.localizedStandardContains(words) == true
        case .note(let note):
            // A note not yet found keeps its words for its verse (§6.3).
            guard thing.found else { return false }
            return (note.body ?? note.transcript)?.localizedStandardContains(words) == true
        }
    }

    private var kept: [KeptThing] {
        let readings = Dictionary(
            model.state.readings.filter { $0.roomID == room.id }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let me = model.me?.id
        let marks = model.state.highlights.compactMap { mark in
            readings[mark.readingID].map { reading in
                KeptThing(id: mark.id, reading: reading, what: .highlight(mark), at: mark.createdAt, ink: mark.ink, found: true)
            }
        }
        let notes = model.state.notes.compactMap { note in
            readings[note.readingID].map { reading in
                KeptThing(
                    id: note.id, reading: reading, what: .note(note), at: note.createdAt,
                    ink: model.ribbonInk(of: note.authorID, in: room),
                    found: note.authorID == me || me.map { note.foundBy.contains($0) } == true)
            }
        }
        return (marks + notes).sorted { $0.at > $1.at }
    }
}

/// One thing kept: a mark, or something said.
private struct KeptThing: Identifiable {
    enum What { case highlight(Highlight), note(Note) }
    let id: UUID
    let reading: Reading
    let what: What
    let at: Date
    let ink: Ink
    let found: Bool

    var verse: VerseAddress {
        switch what {
        case .highlight(let mark): mark.range.start
        case .note(let note): note.verse
        }
    }
    var place: String {
        switch what {
        case .highlight(let mark): mark.range.formatted
        case .note(let note): note.verse.formatted
        }
    }
    var author: UUID {
        switch what {
        case .highlight(let mark): mark.authorID
        case .note(let note): note.authorID
        }
    }
}

extension AppModel {
    /// The words a mark is on, in your own version: from the app, or, for a
    /// licensed one, from the chapters this phone holds. Nil when it holds
    /// none of them; never another version's words in their place (A74).
    func quote(_ range: VerseRange, room: Room) -> String? {
        let words = words(room: room)
        let chapter: ScriptureChapter?
        if let licensed = TranslationRegistry.translation(for: words), !licensed.isBundled {
            let key = "\(words.rawValue)/\(range.bookID)/\(range.chapter)"
            if let held = quotedChapters[key] {
                chapter = held
            } else {
                chapter = scripture.cachedRemoteChapter(range.start, translation: licensed)
                quotedChapters[key] = chapter
            }
        } else {
            chapter = scripture.chapter(range.start, translation: words)
        }
        guard let chapter else { return nil }
        let said = range.verses.prefix(4).compactMap { chapter.text(forVerse: $0) }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .joined(separator: " ")
        return said.isEmpty ? nil : said
    }

    /// Who did something, by first name; nil for you.
    func otherName(_ id: UUID) -> String? {
        id == me?.id ? nil : firstName(person(id)?.name ?? Copy.someone)
    }
}

private struct KeptRow: View {
    @Environment(AppModel.self) private var model
    let thing: KeptThing
    let room: Room

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            LogoRibbon()
                .fill(thing.ink.color)
                .frame(width: 12, height: 40)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                switch thing.what {
                case .highlight(let mark):
                    if let quote = model.quote(mark.range, room: room) {
                        Text(quote)
                            .font(RibbonType.scripture(18))
                            .foregroundStyle(Palette.text)
                            .lineSpacing(4)
                            .lineLimit(4)
                    }
                    line(Copy.markedThis(model.otherName(mark.authorID)))
                case .note(let note):
                    if thing.found {
                        if let said = note.body ?? note.transcript, !said.isEmpty {
                            Text(said)
                                .font(RibbonType.ui(18))
                                .foregroundStyle(Palette.text)
                                .lineLimit(5)
                        } else {
                            Label(Copy.voiceNote, systemImage: "waveform")
                                .font(RibbonType.ui(18))
                                .foregroundStyle(Palette.text)
                        }
                        line(Copy.wrote(model.otherName(note.authorID)))
                    } else {
                        Text(Copy.waitsAtTheVerse)
                            .font(RibbonType.ui(18))
                            .foregroundStyle(Palette.text)
                        line(model.otherName(note.authorID) ?? Copy.you)
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { HairlineRule() }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func line(_ who: String) -> some View {
        Text("\(thing.place). \(who)")
            .font(RibbonType.ui(16))
            .foregroundStyle(PageInk.muted)
    }
}

/// One mark, held up.
private struct Featured: View {
    @Environment(AppModel.self) private var model
    let mark: Highlight
    let reading: Reading
    let room: Room
    var safeTop: CGFloat
    var more: Bool
    var onAnother: () -> Void
    var onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(Copy.saved)
                    .font(RibbonType.displayMedium(28))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if more {
                    RoundControl(symbol: "shuffle", label: Copy.showAnother, tone: .cloth, action: onAnother)
                }
            }
            .padding(.top, safeTop + 8)
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 12) {
                    if let quote = model.quote(mark.range, room: room) {
                        Text(quote)
                            .font(RibbonType.scripture(26))
                            .lineSpacing(5)
                            .lineLimit(7)
                            .minimumScaleFactor(0.8)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("\(mark.range.formatted). \(Copy.markedThis(model.otherName(mark.authorID)))")
                        .font(RibbonType.uiMedium(17))
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .padding(.top, 24)
            .padding(.bottom, 12)
            // One leaves whole before the next arrives.
            .id(mark.id)
            .transition(.asymmetric(insertion: .opacity.animation(RibbonMotion.arrive.delay(0.16)),
                                    removal: .opacity.animation(.easeOut(duration: 0.14))))
        }
        .foregroundStyle(BookCloth.ink)
        .padding(.horizontal, PageInk.margin)
        .readableColumn()
        .cloth(mark.ink.color)
    }
}

/// "The first line you highlight will be here.", with its first words
/// already marked.
private struct FirstLine: View {
    var ink: Ink

    var body: some View {
        var marked = AttributedString(Copy.firstLineMarked)
        marked.backgroundColor = ink.color
        return Text(marked + AttributedString(Copy.firstLineRest))
            .font(RibbonType.displayMedium(28))
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
    }
}
