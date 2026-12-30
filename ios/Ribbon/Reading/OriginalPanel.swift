import SwiftUI
import RibbonCore

// The original (A60, §7), on a page of its own (I48). Owner: *"opening the
// Hebrew should be the verse you highlight and show just that verse that
// way you don't have a million other things"*. The verse as you read it,
// its words under it in the order they were written, and at the foot the
// one you touch: what it means, how it is said, and where else it is.

/// What the page was opened on, held so that it can leave still saying it.
struct OriginalShown: Identifiable {
    let id = UUID()
    var selection: OriginalSelection
    /// The page's own text, verse by verse, and where its poetic lines are
    /// glued, so a line reads with its break.
    var texts: [Int: String]
    var breaks: [Int: [Int]]
    /// The word to open on: the one held, when there was one.
    var opening: OriginalSelection.WordID?
}

/// The same word in another verse, and what your version says for it.
struct SameWord: Identifiable {
    var id: String { at.formatted }
    var at: VerseAddress
    var said: String
}

struct OriginalPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let shown: OriginalShown
    let room: Room
    /// The version on the page: yours.
    let translation: TranslationID
    var alsoSaid: (String, VerseAddress) -> [SameWord]
    var onGo: (VerseAddress) -> Void
    var onClose: () -> Void

    @State private var openWord: OriginalSelection.WordID?
    @State private var same: [SameWord] = []
    @State private var grammarOpen = false
    /// Strong's dictionary and the grammar's long forms, once read off the
    /// main thread. Until then a word shows without them; the dictionary is
    /// over a megabyte, and the page must not wait on it to open.
    @State private var lexicon: Lexicon?
    @State private var parsings: Parsings?
    /// Licensed versions read by others here, streamed for this page.
    @State private var streamed: [TranslationID: ScriptureChapter] = [:]
    /// Under VoiceOver, opening the page hands the listener its heading.
    @AccessibilityFocusState private var headingFocused: Bool

    private var selection: OriginalSelection { shown.selection }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                content
                    .padding(.horizontal, PageInk.margin)
                    .padding(.top, 20)
                    .padding(.bottom, 32)
                    .readableColumn()
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) { foot }
            // Nothing runs under the clock.
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(Palette.ground, ignoresSafeAreaEdges: .top)
            }
            .onChange(of: openWord, initial: true) { _, open in
                guard let open else { return }
                // Clear of the plate, which has just grown.
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.05))
                    withAnimation(RibbonMotion.settle(still: reduceMotion)) { proxy.scrollTo(open, anchor: .center) }
                }
            }
        }
        .room()
        .preferredColorScheme(.dark)
        .accessibilityAction(.escape) { onClose() }
        .onAppear {
            if openWord == nil { openWord = shown.opening }
        }
        .task {
            // The dictionary and the grammar are read once, the first time
            // anybody opens this, and not on the main thread.
            let store = model.original
            let read = await Task.detached(priority: .userInitiated) {
                (store.lexicon, store.parsings)
            }.value
            lexicon = read.0
            parsings = read.1
        }
        .task(id: streamKey) { await stream() }
        .task(id: openWord) {
            grammarOpen = false
            same = []
            guard let word = opened, let strongs = word.word.strongs else { return }
            // After the plate is up: looking through the book can wait for it.
            try? await Task.sleep(for: .seconds(0.3))
            guard !Task.isCancelled else { return }
            let found = alsoSaid(strongs, address(of: word))
            withAnimation(RibbonMotion.settle(still: reduceMotion)) { same = found }
        }
        .task {
            try? await Task.sleep(for: .seconds(RibbonMotion.arriveDuration))
            if UIAccessibility.isVoiceOverRunning { headingFocused = true }
        }
    }

    private var isHebrew: Bool { selection.language != .greek }

    private var opened: OriginalSelection.Word? {
        openWord.flatMap { id in selection.verses.flatMap(\.words).first { $0.id == id } }
    }

    private func address(of word: OriginalSelection.Word) -> VerseAddress {
        VerseAddress(bookID: selection.bookID, chapter: selection.chapter, verse: word.verse)
    }

    private var content: some View {
        let section = roomSection
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(VerseRange(
                    bookID: selection.bookID, chapter: selection.chapter,
                    startVerse: selection.range.startVerse, endVerse: selection.range.endVerse).formatted)
                    .font(RibbonType.displayMedium(28))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($headingFocused)
                Spacer(minLength: 8)
                Text(selection.language.rawValue.capitalized)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
            }
            ForEach(selection.verses) { verse in
                verseWords(verse)
            }
            if selection.hasWholeFallback {
                Text(Copy.originalWholeVerse(versionName(translation)))
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 20)
            }
            if section != .omitted {
                inThisRoom(section)
                    .padding(.top, 32)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: The words

    @ViewBuilder
    private func verseWords(_ verse: OriginalSelection.Verse) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            if let text = shown.texts[verse.verse] {
                Text(OriginalSelection.spoken(text, from: 0, to: text.utf16.count, breaks: shown.breaks[verse.verse] ?? []))
                    .font(RibbonType.scripture(22))
                    .lineSpacing(5)
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Hebrew and Aramaic read from the right: the first word is the
            // rightmost, and a row that wraps carries on from the right.
            WordFlow(rightToLeft: isHebrew, spacing: 4, lineSpacing: 12) {
                ForEach(verse.words) { word in
                    wordColumn(word).id(word.id)
                }
            }
            // The first letter stands on the margin, not its touch.
            .padding(.horizontal, -10)
        }
        .padding(.top, 16)
    }

    private func wordColumn(_ word: OriginalSelection.Word) -> some View {
        let open = openWord == word.id
        let hebrew = word.word.language(in: selection.bookID) != .greek
        return Button {
            // One open at a time; the open one again closes it. Settling,
            // as a note does — and under reduce motion, a fade.
            withAnimation(RibbonMotion.settle) {
                openWord = open ? nil : word.id
            }
        } label: {
            VStack(spacing: 4) {
                Text(word.word.text)
                    .font(RibbonType.original(hebrew ? 36 : 28, hebrew: hebrew))
                    .foregroundStyle(open ? Palette.chartreuse : Palette.text)
                    // Room above and below for the points, so a vowel
                    // under a letter is never clipped.
                    .padding(.vertical, hebrew ? 4 : 1)
                Text(word.rendering ?? Copy.originalNotOnItsOwn)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(open ? Palette.text : PageInk.muted)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                PageInk.field.opacity(open ? 1 : 0),
                in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // One element per word — a button is one already — read the way
        // it is said rather than in the original's own letters (§7.3).
        .accessibilityLabel(Copy.originalWordSpoken(
            word.word.translit, word.rendering ?? Copy.originalNotOnItsOwn, grammar(of: word) ?? ""))
        .accessibilityAddTraits(open ? [.isSelected] : [])
    }

    private func grammar(of word: OriginalSelection.Word) -> String? {
        guard let parse = word.word.parse else { return nil }
        return parsings?.describe(parse)
    }

    // MARK: The foot

    /// What to do, until a word is touched; then the word.
    private var foot: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let word = opened {
                ScrollView {
                    wordDetail(word)
                        .padding(.horizontal, PageInk.margin)
                        .padding(.top, 28)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 340)
                .fixedSize(horizontal: false, vertical: true)
                .id(word.id)
                WordActions(room: room, word: given(word), verse: address(of: word), onBack: back)
                    .padding(.horizontal, PageInk.margin)
                    .padding(.top, 20)
            } else {
                HStack(spacing: 16) {
                    RoundControl(symbol: "chevron.left", label: Copy.back, action: onClose)
                        .keyboardShortcut(.cancelAction)
                    Text(Copy.tapAWord)
                        .font(RibbonType.ui(18))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, PageInk.margin)
                .padding(.top, 20)
            }
        }
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .readableColumn()
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                .fill(PageInk.raised)
                .ignoresSafeArea(edges: .bottom)
        }
        .animation(RibbonMotion.settle(still: reduceMotion), value: openWord)
    }

    /// Back out of the word first, then out of the verse.
    private func back() { openWord = nil }

    private func given(_ word: OriginalSelection.Word) -> GivenWord {
        GivenWord(
            text: word.word.text, translit: word.word.translit, rendering: word.rendering,
            meaning: word.word.strongs.flatMap { lexicon?.entry($0) }?.definition,
            strongs: word.word.strongs, isHebrew: word.word.language(in: selection.bookID) != .greek)
    }

    /// A word, opened: what your version says for it and how it is said,
    /// the word itself, Strong's definition, where else it is; and the
    /// grammar behind a line, for whoever wants it.
    private func wordDetail(_ word: OriginalSelection.Word) -> some View {
        let entry = word.word.strongs.flatMap { lexicon?.entry($0) }
        let hebrew = word.word.language(in: selection.bookID) != .greek
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(word.rendering ?? Copy.originalNotOnItsOwn)
                        .font(RibbonType.displayMedium(28))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(word.word.translit)
                        .font(RibbonType.scriptureItalic(18))
                        .foregroundStyle(PageInk.muted)
                }
                Spacer(minLength: 8)
                Text(word.word.text)
                    .font(RibbonType.original(hebrew ? 48 : 36, hebrew: hebrew))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityHidden(true)
            }
            if let entry, !entry.definition.isEmpty {
                Text(entry.definition)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
            }
            if !same.isEmpty {
                Text(Copy.sameWordAlso)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
                    .padding(.top, 18)
                    .padding(.bottom, 8)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(same) { one in
                            Button { onGo(one.at) } label: {
                                HStack(spacing: 10) {
                                    Text("\(one.at.chapter):\(one.at.verse)")
                                        .font(RibbonType.uiMedium(16))
                                        .foregroundStyle(PageInk.muted)
                                    Text(one.said)
                                        .font(RibbonType.scripture(18))
                                        .foregroundStyle(Palette.text)
                                }
                                .lineLimit(1)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 48)
                                .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                    .padding(.horizontal, PageInk.margin)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -PageInk.margin)
            }
            if grammar(of: word) != nil || entry != nil {
                Button { withAnimation(RibbonMotion.settle(still: reduceMotion)) { grammarOpen.toggle() } } label: {
                    HStack {
                        Text(Copy.wordGrammar).font(RibbonType.ui(16)).foregroundStyle(PageInk.muted)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(PageInk.muted)
                            .rotationEffect(.degrees(grammarOpen ? 180 : 0))
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .padding(.top, 8)
                if grammarOpen {
                    VStack(alignment: .leading, spacing: 4) {
                        if let grammar = grammar(of: word) { Text(grammar) }
                        if let entry {
                            Text("\(Text(entry.lemma).font(RibbonType.original(20, hebrew: hebrew)))  \(Text(entry.translit).font(RibbonType.scriptureItalic(16)))")
                        }
                        if let strongs = word.word.strongs {
                            Text(Copy.originalStrongs(strongs)).foregroundStyle(PageInk.muted)
                        }
                    }
                    .font(RibbonType.ui(16))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    // MARK: In this room

    /// Everyone else in the room, and the version each reads.
    private var roomPeople: [RoomPerson] {
        model.members(of: room)
            .filter { $0.personID != model.me?.id }
            .compactMap { model.person($0.personID) }
            .map { RoomPerson(id: $0.id, name: $0.name, version: $0.translation) }
    }

    /// How the room's versions say the selection, grouped by what they say
    /// (A62, §13.3) — worked out in `RoomSection`, drawn here.
    private var roomSection: RoomSection {
        RoomSection.of(
            yours: translation,
            me: model.me?.id,
            others: roomPeople,
            saying: { says(in: $0) },
            versionName: { versionName($0) },
            notOnThisPhone: Copy.originalNotOnThisPhone)
    }

    /// A phrase is set large, as it is on the page; a whole verse, or more
    /// than one, a step smaller so the blocks stay a few lines each.
    private var roomWordsSize: CGFloat {
        !selection.spansVerses && selection.verses.contains(where: \.isPartial) ? 19 : 16
    }

    /// Only where the room reads more than one version: a room of one
    /// version has nothing to compare, and says nothing (the caller leaves
    /// it out). Blocks arrive on `settle`, and at once under reduce motion.
    private func inThisRoom(_ section: RoomSection) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            switch section {
            case .omitted:
                EmptyView()
            case .agrees(let agreement):
                // No heading, and the words are not said a third time: the
                // page and the words above already say them. The others'
                // faces, then the one line.
                HStack(alignment: .center, spacing: 10) {
                    if !agreement.faces.isEmpty {
                        RoomFaces(readers: agreement.faces, room: room)
                    }
                    Text(agreement.line)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(Palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(agreement.spoken)
                .transition(.opacity)
            case .blocks(let blocks):
                QuietLine(Copy.originalInThisRoom)
                    .accessibilityAddTraits(.isHeader)
                    .transition(.opacity)
                ForEach(blocks) { block in
                    roomBlock(block)
                        .transition(.opacity)
                }
            }
        }
        .padding(.top, 4)
        .animation(RibbonMotion.settle(still: reduceMotion), value: Self.shape(of: section))
    }

    /// What changing makes the section move: which blocks there are, not
    /// the words inside them as the handles go.
    private static func shape(of section: RoomSection) -> [String] {
        switch section {
        case .omitted: return []
        case .agrees: return ["agrees"]
        case .blocks(let blocks): return blocks.map(\.id)
        }
    }

    /// One thing said: the versions that say it in small caps, the words in
    /// Literata, and who reads it. Yours has no card — its label says it is
    /// yours. One element to VoiceOver: the words, the versions, every name.
    private func roomBlock(_ block: RoomBlock) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            QuietLine(block.label, color: PageInk.muted)
                .fixedSize(horizontal: false, vertical: true)
            roomWords(block)
                .fixedSize(horizontal: false, vertical: true)
            if !block.readers.isEmpty {
                HStack(alignment: .center, spacing: 10) {
                    RoomFaces(readers: block.faces, room: room)
                    QuietLine(block.names, color: PageInk.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(block.spoken)
    }

    /// Yours at full strength. Another rendering with the words yours does
    /// not use at full strength and Medium, and the words it shares a step
    /// back — weight as well as tone. A whole verse standing in is muted
    /// throughout, as it always was; a version not here says so.
    private func roomWords(_ block: RoomBlock) -> Text {
        let size = roomWordsSize
        switch block.kind {
        case .notOnThisPhone:
            return Text(block.words)
                .font(RibbonType.ui(16))
                .foregroundStyle(Palette.muted)
        case .yours:
            return Text(block.words)
                .font(RibbonType.scripture(size))
                .foregroundStyle(Palette.text)
        case .other:
            guard !block.isWholeVerse else {
                return Text(block.words)
                    .font(RibbonType.scripture(size))
                    .foregroundStyle(Palette.muted)
            }
            let shared: Color = Palette.text.opacity(0.7)
            let differs: Color = Palette.text
            var words = AttributedString()
            for run in block.runs {
                var piece = AttributedString(run.text)
                piece.foregroundColor = run.differs ? differs : shared
                if run.differs { piece.font = RibbonType.scriptureMedium(size) }
                words += piece
            }
            return Text(words)
                .font(RibbonType.scripture(size))
        }
    }

    /// One version's words for the selection, from its text and links as
    /// this phone holds them; nil when its text is not here.
    private func says(in version: TranslationID) -> [OriginalSaying]? {
        if version == translation {
            return selection.says(texts: shown.texts, breaks: shown.breaks, links: nil, exact: true)
        }
        guard let chapter = chapter(in: version) else { return nil }
        let links = model.original.links(
            version, bookID: selection.bookID, chapter: selection.chapter, readerChapter: chapter)
        return selection.says(
            texts: chapter.ownTexts(), breaks: chapter.ownSpanBreaks(), links: links, exact: false)
    }

    /// Another version's chapter: a bundled one always, a licensed one once
    /// it has streamed here.
    private func chapter(in version: TranslationID) -> ScriptureChapter? {
        if TranslationRegistry.isBundled(version) {
            return model.scripture.book(selection.bookID, translation: version)?.chapter(selection.chapter)
        }
        return streamed[version].flatMap { $0.n == selection.chapter ? $0 : nil }
    }

    private func versionName(_ version: TranslationID) -> String {
        TranslationRegistry.translation(for: version)?.displayName ?? version.rawValue.uppercased()
    }

    // MARK: Licensed versions

    private var licensedWanted: [Translation] {
        var seen: Set<TranslationID> = [translation]
        return roomPeople
            .map(\.version)
            .filter { seen.insert($0).inserted }
            .compactMap { TranslationRegistry.translation(for: $0) }
            .filter { !$0.isBundled && $0.isConfigured }
    }

    private var streamKey: String {
        licensedWanted.map(\.id.rawValue).joined(separator: ",") + "/\(selection.bookID)/\(selection.chapter)"
    }

    /// The licensed versions others here read: from what this phone already
    /// holds, or through the same path the page streams its own by, when
    /// there is a connection. What will not come says so.
    private func stream() async {
        let address = VerseAddress(bookID: selection.bookID, chapter: selection.chapter, verse: 1)
        for licensed in licensedWanted where streamed[licensed.id]?.n != selection.chapter {
            if let held = model.scripture.cachedRemoteChapter(address, translation: licensed) {
                streamed[licensed.id] = held
                continue
            }
            guard model.isOnline else { continue }
            if let chapter = await model.scripture.ensureRemoteChapter(address, translation: licensed) {
                guard !Task.isCancelled else { return }
                withAnimation(RibbonMotion.arrive) { streamed[licensed.id] = chapter }
            }
        }
    }
}

/// A few faces, overlapping, first on top (A62): the app's portrait — a
/// monogram in the person's ink where there is no picture — each cut from
/// the one under it by a ring of the panel's own paper and a hairline. Not
/// a shadow, not glass. The row's names are beside it, not in it.
struct RoomFaces: View {
    @Environment(AppModel.self) private var model
    let readers: [RoomReader]
    let room: Room

    static let face: CGFloat = 30
    static let step: CGFloat = 21

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(Array(readers.enumerated()), id: \.element.id) { index, reader in
                PortraitView(
                    person: model.person(reader.id),
                    ink: model.membership(of: reader.id, in: room.id)?.ink,
                    size: Self.face - 4,
                    image: model.portrait(reader.id))
                .overlay(Circle().strokeBorder(Palette.rule, lineWidth: 1))
                .padding(2)
                .background(Circle().fill(Palette.ground))
                .offset(x: Self.step * CGFloat(index))
                .zIndex(Double(readers.count - index))
            }
        }
        .frame(
            width: Self.face + Self.step * CGFloat(max(0, readers.count - 1)),
            height: Self.face,
            alignment: .leading)
        .accessibilityHidden(true)
    }
}

/// Word columns set like words: as many to a row as fit, the next row under
/// it. Right to left for Hebrew and Aramaic, decided here rather than by
/// the environment, so the order does not depend on how the system mirrors
/// a custom layout.
struct WordFlow: Layout {
    var rightToLeft = false
    var spacing: CGFloat = 2
    var lineSpacing: CGFloat = 8
    /// The widest a column is set before its words wrap — a phrase a
    /// version says for one word can be long.
    var widest: CGFloat = 150

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = rows(of: subviews, in: width)
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(0, rows.count - 1))
        let used = rows.map(\.width).max() ?? 0
        return CGSize(width: width.isFinite ? width : used, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(of: subviews, in: bounds.width) {
            var x = rightToLeft ? bounds.maxX : bounds.minX
            for item in row.items {
                if rightToLeft { x -= item.size.width }
                subviews[item.index].place(
                    at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(item.size))
                x += rightToLeft ? -spacing : item.size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var items: [(index: Int, size: CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(of subviews: Subviews, in width: CGFloat) -> [Row] {
        let cap = width.isFinite ? min(widest, width) : widest
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            if size.width > cap {
                size = subviews[index].sizeThatFits(ProposedViewSize(width: cap, height: nil))
            }
            let needed = row.items.isEmpty ? size.width : row.width + spacing + size.width
            if !row.items.isEmpty, needed > width {
                rows.append(row)
                row = Row()
            }
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append((index: index, size: size))
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}
