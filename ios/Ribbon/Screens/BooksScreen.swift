import SwiftUI
import RibbonCore

// Books (I48): the shelf. The one you are in stands at the top with its
// front to you and its chapters beside it; under it all sixty-six, spine
// out, in the order they come. A book this room has opened has its colour;
// one nobody has opened is still in the dark; one you finished keeps its
// ember. No lengths, no counts, no estimates (S13): the shelf is a place,
// not a plan.

struct BooksScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let room: Room
    var onOpen: (Reading, ReadingPlace?) -> Void

    @State private var query = ""
    @State private var hits: [ScriptureStore.SearchHit] = []
    @State private var searching = false
    @State private var width: CGFloat = 342
    /// The book taken down.
    @State private var taken: BibleBook?
    /// Where to open once the sheet has gone: the book comes up after it,
    /// never through it.
    @State private var staged: (bookID: String, place: VerseAddress?)?

    private var translation: TranslationID { model.words(room: room) }
    private var trimmed: String { query.trimmingCharacters(in: .whitespaces) }
    /// Two characters is where the shelf turns into a search (S13).
    private var hasQuery: Bool { trimmed.count >= 2 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.books)
                    .font(RibbonType.displayMedium(40))
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 24)
                SearchField(text: $query, prompt: Copy.searchBooks)
                    .padding(.top, 16)
                if hasQuery {
                    results.padding(.top, 12)
                } else {
                    if let reading = model.openReading(in: room) {
                        current(reading).padding(.top, 32)
                    }
                    elsewhere
                    shelves.padding(.top, 36)
                    Text(Copy.booksFootnote)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(PageInk.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 32)
                }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 40)
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .clearOfTheClock()
#if DEBUG
        .defaultScrollAnchor(SampleScene.asked == .booksLower ? .bottom : .top)
        .onAppear { if SampleScene.asked == .search { query = "ruth 2" } }
#endif
        // Measured from outside the page: a shelf laid out from its own
        // width would push that width out, and be laid out again.
        .onGeometryChange(for: CGFloat.self) { min($0.size.width, 620) - PageInk.margin * 2 } action: { width = $0 }
        .scrollDismissesKeyboard(.immediately)
        .task(id: "\(translation.rawValue)\u{1}\(trimmed)") { await search() }
        .sheet(item: $taken, onDismiss: open) { book in
            BookSheet(room: room, book: book) { place in
                staged = (book.id, place)
                taken = nil
            }
        }
    }

    private func search() async {
        guard hasQuery else {
            hits = []
            searching = false
            return
        }
        searching = true
        // A keystroke is not a search: a moment to finish the word, which
        // the next keystroke cancels before any book is opened.
        try? await Task.sleep(for: .milliseconds(200))
        guard !Task.isCancelled else { return }
        let found = await model.scripture.hits(matching: trimmed, translation: translation)
        guard !Task.isCancelled else { return }
        hits = found
        searching = false
    }

    private func open() {
        guard let staged else { return }
        self.staged = nil
        onOpen(model.reading(of: staged.bookID, in: room), staged.place.map { .verse($0) })
    }

    // MARK: The one you're in

    private func current(_ reading: Reading) -> some View {
        let book = Bible.book(id: reading.bookID)
        let mine = model.myPosition(in: reading)
        let others = model.openReadings(in: room).dropFirst()
        return VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 20) {
                Button { onOpen(reading, nil) } label: {
                    BookCover(
                        bookID: reading.bookID, width: 116, height: 164,
                        ribbon: model.me.map { model.ribbonInk(of: $0.id, in: room) } ?? .indigo)
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(Copy.openAt(mine.chapterFormatted))
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.youreReading)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(PageInk.muted)
                    Text(book?.name ?? reading.bookID)
                        .font(RibbonType.displayMedium(28))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    if let book {
                        ChapterStrip(book: book, here: mine.chapter) { chapter in
                            onOpen(reading, chapter == mine.chapter ? nil
                                : .verse(VerseAddress(bookID: book.id, chapter: chapter, verse: 1)))
                        }
                        .padding(.top, 10)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(others) { other in
                Button { onOpen(other, nil) } label: {
                    PageRow(
                        Bible.book(id: other.bookID)?.name ?? other.bookID,
                        detail: Copy.alsoOpen
                    ) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(BookCloth.color(other.bookID))
                            .frame(width: 28, height: 40)
                    }
                }
                .buttonStyle(.pressable)
            }
        }
    }

    /// The books you finished with people you no longer read with (I47).
    @ViewBuilder
    private var elsewhere: some View {
        let books = model.booksFromElsewhere
        if !books.isEmpty {
            NavigationLink {
                ElsewhereShelfScreen { bookID in
                    model.pendingBook = model.reading(of: bookID, in: room)
                }
            } label: {
                PageRow(
                    Copy.readBeforeElsewhere,
                    detail: ListFormatter.localizedString(byJoining: books.reversed().prefix(3).map {
                        Bible.book(id: $0.bookID)?.name ?? $0.bookID
                    })
                ) {
                    EmberView(scale: .small).scaleEffect(0.7).frame(width: 40, height: 36)
                }
            }
            .buttonStyle(.pressable)
            .padding(.top, 20)
        }
    }

    // MARK: The shelf

    private var shelves: some View {
        let opened = Set(model.openReadings(in: room).map(\.bookID))
        let finished = Set(model.shelf(of: room).map(\.bookID))
        return VStack(alignment: .leading, spacing: 32) {
            ForEach(Bible.sections, id: \.section) { section, books in
                VStack(alignment: .leading, spacing: 14) {
                    Text(section.rawValue)
                        .font(RibbonType.displayMedium(22))
                        .foregroundStyle(Palette.text)
                        .accessibilityAddTraits(.isHeader)
                    if typeSize.isAccessibilitySize {
                        // Words turned on their side cannot grow, so for
                        // whoever needs them large the shelf is a list.
                        ForEach(books) { book in
                            Button { taken = book } label: { PageRow(book.name) }
                                .buttonStyle(.pressable)
                        }
                    } else {
                        shelf(books, section: section, opened: opened, finished: finished)
                    }
                }
            }
        }
    }

    private func shelf(_ books: [BibleBook], section: BibleSection, opened: Set<String>, finished: Set<String>) -> some View {
        let gap: CGFloat = 4
        // Seven to a board on a phone: each spine as wide as a finger.
        let across = max(1, Int((width + gap) / (44 + gap)))
        let spine = max(1, ((width - gap * CGFloat(across - 1)) / CGFloat(across)).rounded(.down))
        let boards = stride(from: 0, to: books.count, by: across).map {
            Array(books.enumerated())[$0..<min($0 + across, books.count)]
        }
        return VStack(alignment: .leading, spacing: 20) {
            ForEach(Array(boards.enumerated()), id: \.offset) { _, board in
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: gap) {
                        ForEach(board, id: \.element.id) { index, book in
                            Button { taken = book } label: {
                                BookSpine(
                                    book: book, index: index, width: spine,
                                    opened: opened.contains(book.id) || finished.contains(book.id),
                                    finished: finished.contains(book.id))
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel(Copy.bookSpoken(
                                book.name, reading: opened.contains(book.id), finished: finished.contains(book.id)))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // The board they stand on.
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(PageInk.field)
                        .frame(height: 3)
                }
            }
        }
    }

    // MARK: Found

    @ViewBuilder
    private var results: some View {
        if hits.isEmpty {
            if !searching {
                Text(Copy.nothingMatches)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
                    .padding(.top, 12)
            }
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(hits.enumerated()), id: \.offset) { _, hit in
                    switch hit {
                    case .reference(let address):
                        Button { go(address) } label: { PageRow(Copy.openAt(trimmed.contains(":") ? address.formatted : address.chapterFormatted)) }
                            .buttonStyle(.pressable)
                    case .book(let id):
                        if let book = Bible.book(id: id) {
                            Button { taken = book } label: {
                                PageRow(book.name) {
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(BookCloth.color(id))
                                        .frame(width: 28, height: 40)
                                }
                            }
                            .buttonStyle(.pressable)
                        }
                    case .verse(let address, let text):
                        Button { go(address) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(address.formatted)
                                    .font(RibbonType.uiMedium(16))
                                    .foregroundStyle(PageInk.muted)
                                Text(text)
                                    .font(RibbonType.scripture(18))
                                    .foregroundStyle(Palette.text)
                                    .lineLimit(3)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(.vertical, 14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(alignment: .bottom) { HairlineRule() }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressable)
                    }
                }
            }
        }
    }

    private func go(_ address: VerseAddress) {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        // A reference with no such chapter opens the book where it can.
        let last = Bible.book(id: address.bookID)?.chapterCount ?? 1
        let place = address.chapter > last
            ? VerseAddress(bookID: address.bookID, chapter: last, verse: 1) : address
        onOpen(model.reading(of: place.bookID, in: room), .verse(place))
    }
}

/// The chapters round where you are, as many as fit, and a way on through
/// the rest.
private struct ChapterStrip: View {
    var book: BibleBook
    var here: Int
    var onChapter: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(1...max(1, book.chapterCount), id: \.self) { chapter in
                        Button { onChapter(chapter) } label: {
                            ChapterNumber(chapter: chapter, here: chapter == here, cloth: BookCloth.color(book.id))
                        }
                        .buttonStyle(.pressable)
                        .id(chapter)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(max(1, here - 1), anchor: .leading) }
        }
    }
}

struct ChapterNumber: View {
    var chapter: Int
    var here: Bool
    var cloth: Color

    var body: some View {
        Text("\(chapter)")
            .font(RibbonType.uiMedium(18))
            .foregroundStyle(here ? BookCloth.ink : Palette.text)
            .frame(minWidth: 44, minHeight: 44)
            .background(here ? cloth : PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            .contentShape(Rectangle())
            .accessibilityLabel(Copy.chapterSpoken(chapter))
            .accessibilityAddTraits(here ? [.isSelected] : [])
    }
}

private struct BookSpine: View {
    var book: BibleBook
    var index: Int
    var width: CGFloat
    var opened: Bool
    var finished: Bool

    /// Tall enough for its name, and a thick book a little taller, as books
    /// are.
    private var height: CGFloat {
        let named = ((CGFloat(book.name.count) * 8.6 + 48) / 4).rounded() * 4
        return max(named, 108 + min(56, CGFloat(book.chapterCount)))
    }

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4, style: .continuous)
            .fill(opened ? BookCloth.color(book.id) : BookCloth.closed(book.section, index))
            .frame(width: width, height: height)
            .overlay {
                Text(book.name)
                    .font(.custom("AlegreyaSans-Medium", fixedSize: 17))
                    .foregroundStyle(opened ? BookCloth.ink : Palette.text.opacity(0.86))
                    .lineLimit(1)
                    .fixedSize()
                    .rotationEffect(.degrees(90))
                    .frame(width: width, height: height)
                    .offset(y: finished ? -10 : 0)
            }
            .overlay(alignment: .bottom) {
                if finished {
                    Circle()
                        .fill(Palette.flameCore)
                        .frame(width: 9, height: 9)
                        .padding(.bottom, 12)
                }
            }
            .contentShape(Rectangle())
    }
}

// MARK: - A book taken down

/// A book off the shelf: its colour, its name in both languages, and every
/// chapter of it.
struct BookSheet: View {
    @Environment(AppModel.self) private var model
    let room: Room
    let book: BibleBook
    var onOpen: (VerseAddress?) -> Void

    var body: some View {
        let reading = model.openReadings(in: room).first { $0.bookID == book.id }
        let finished = model.shelf(of: room).contains { $0.bookID == book.id }
        let mine = reading.map { model.myPosition(in: $0) }
        let title = OriginalTitle.of(book.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title.text)
                        .font(RibbonType.original(22, hebrew: title.hebrew))
                        .foregroundStyle(BookCloth.quiet)
                        .accessibilityHidden(true)
                    Text(book.name)
                        .font(RibbonType.displayMedium(40))
                        .foregroundStyle(BookCloth.ink)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Bookplate(
                        title: mine.map { Copy.openAt($0.chapterFormatted) }
                            ?? (finished ? Copy.readAgain : Copy.readBook(book.name)),
                        tone: .cloth
                    ) { onOpen(nil) }
                        .padding(.top, 20)
                        .padding(.bottom, 8)
                }
                .padding(.horizontal, PageInk.margin)
                .padding(.top, 40)
                .cloth(BookCloth.color(book.id))

                if book.chapterCount > 1 {
                    Text(Copy.chooseAChapter)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(PageInk.muted)
                        .padding(.horizontal, PageInk.margin)
                        .padding(.top, 16)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(1...book.chapterCount, id: \.self) { chapter in
                            Button {
                                onOpen(chapter == mine?.chapter ? nil
                                    : VerseAddress(bookID: book.id, chapter: chapter, verse: 1))
                            } label: {
                                ChapterNumber(
                                    chapter: chapter, here: chapter == mine?.chapter,
                                    cloth: BookCloth.color(book.id))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                    .padding(.horizontal, PageInk.margin)
                    .padding(.top, 12)
                }
            }
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .room()
        .presentationBackground(Palette.ground)
        .presentationDetents(book.chapterCount > 20 ? [.large] : [.fraction(0.62), .large])
        .presentationDragIndicator(.visible)
    }
}
