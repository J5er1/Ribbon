import SwiftUI
import RibbonCore

// S10 — the shelf: every book this room has read, kept as embers in the
// room's alabaster jar (I46), which stands on the hearth beside the fire
// (I47). The jar opens onto each of them, the latest first. No sorting, no
// filtering — a shelf you can sort is a database.
//
// Something someone said (S23) is searched from the jar's page, where what
// it searches lives, once anybody has said something (I47).

struct NoteSearch: View {
    @Environment(AppModel.self) private var model
    let room: Room
    /// A note found, opened where it was left — in its own book (S23).
    var onOpenNote: (Reading, VerseAddress) -> Void

    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }
    /// Two characters is where a search begins (S13, S23).
    private var searching: Bool { trimmedQuery.count >= 2 }

    var body: some View {
        let found = searching ? model.notes(in: room, matching: query) : []
        VStack(alignment: .leading, spacing: 16) {
            CentredTextField(
                text: $query, prompt: Copy.findSomethingSaid, submitLabel: .search,
                centred: false, focus: $searchFocused)
                .autocorrectionDisabled()

            if !found.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(found) { note in
                        foundRow(note)
                    }
                }
                .padding(.horizontal, RibbonShape.textInset)
                .transition(.opacity)
            } else if searching {
                Text(Copy.nothingMatches)
                    .font(RibbonType.ui(15))
                    .foregroundStyle(Palette.muted)
                    .padding(.horizontal, RibbonShape.textInset)
                    .transition(.opacity)
            }
        }
        .animation(RibbonMotion.arrive, value: searching)
        .animation(RibbonMotion.arrive, value: found.map(\.id))
    }

    /// One note found: where it is and whose, then its words around what was
    /// searched for.
    private func foundRow(_ note: Note) -> some View {
        let said = note.body ?? note.transcript ?? ""
        let name = note.authorID == model.me?.id ? Copy.you : firstName(model.person(note.authorID)?.name ?? "")
        return Button {
            searchFocused = false
            if let reading = model.state.readings.first(where: { $0.id == note.readingID }) {
                onOpenNote(reading, note.verse)
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                SmallCaps("\(note.verse.formatted) · \(name)", size: 12, color: Palette.text.opacity(0.8))
                Text(excerpt(said, around: trimmedQuery))
                    .font(RibbonType.ui(15))
                    .foregroundStyle(Palette.text.opacity(0.7))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.noteFound(note.verse.formatted, by: name) + ". " + said)
        .accessibilityAddTraits(.isButton)
    }

    /// The words around the match, so one late in a long note is still on
    /// the two lines a row has: from the start of a word a little before it.
    private func excerpt(_ said: String, around query: String) -> String {
        guard let match = said.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]),
              said.distance(from: said.startIndex, to: match.lowerBound) > 48
        else { return said }
        var start = said.index(match.lowerBound, offsetBy: -40)
        while start > said.startIndex, !said[said.index(before: start)].isWhitespace {
            start = said.index(before: start)
        }
        return "…" + said[start...]
    }
}

/// The room's jar, opened (I46): the jar, and every book in it, the latest
/// first — each its ember, its name and when it was read, and each opening
/// its record out of its ember.
struct JarScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room

    var body: some View {
        let kept = model.shelf(of: room)
        RibbonScreen(title: Copy.theShelf, lede: Copy.theJarLede, onBack: { dismiss() }) {
            VStack(alignment: .leading, spacing: 14) {
                if model.somethingSaid(in: room) {
                    NoteSearch(room: room) { reading, verse in
                        // The book opens over the room at the note, as a
                        // tapped notification opens it.
                        model.pendingDestination = .verse(roomID: reading.roomID, readingID: reading.id, verse: verse)
                    }
                    .padding(.bottom, 12)
                }
                JarView(embers: kept.map(JarEmber.init), width: 150)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 12)
                ForEach(kept.reversed()) { reading in
                    let name = Bible.book(id: reading.bookID)?.name ?? reading.bookID
                    NavigationLink(value: reading.id) {
                        HStack(spacing: 14) {
                            EmberView(scale: .small, shape: EmberView.shape(of: reading.id))
                                // Its record opens out of it (I45).
                                .flowSource(.ember(reading.id))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(name)
                                    .font(RibbonType.display(20))
                                    .foregroundStyle(Palette.text)
                                SmallCaps(
                                    RibbonClock.emberRange(
                                        start: reading.startedAt,
                                        end: reading.finishedAt ?? reading.startedAt),
                                    size: 11)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// S11 — an ember: one finished book's complete record. Immutable, and the
// source of the printed keepsake.
struct EmberRecordScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let reading: Reading
    /// Opening a quoted verse in its book. Nil for a book whose room you
    /// have left (A67): its embers stay on your shelf (§6.8), but there is
    /// no room any more to open them in, so their verses are quoted rather
    /// than offered — a control that does nothing is not drawn (§6.1).
    var onOpenVerse: ((VerseAddress) -> Void)?
    /// Starting the book again, in the room it was read in. Nil where the
    /// record is opened from your own shelf on You (A67): reading a book
    /// again belongs to the room, not to you, so there it is not offered.
    var onReadAgain: ((String) -> Void)? = nil

    /// A licensed version's chapters, for the highlights' quotes (A74):
    /// this phone's copy where it has one, or streamed for this screen.
    @State private var licensedChapters: [LicensedChapter: ScriptureChapter] = [:]
    /// The chapters that would not come — no copy here, and no connection
    /// or no answer. Their quotes say so rather than standing empty.
    @State private var wouldNotCome: Set<LicensedChapter> = []
    /// Taking it off the shelf, asked first (I47).
    @State private var takingOff: ConfirmState?

    private struct LicensedChapter: Hashable {
        var translation: TranslationID
        var chapter: Int
    }

    private var book: BibleBook? { Bible.book(id: reading.bookID) }
    private var notes: [Note] { model.notes(in: reading) }
    private var highlights: [Highlight] { model.highlights(in: reading) }
    /// The version the record reads in: your own (A60).
    private var translation: TranslationID { model.words(room: model.room(of: reading)) }
    /// That version, when it is one that streams rather than one in the
    /// bundle. Nil for a bundled version, and for one this build does not
    /// know, which is looked for in the bundle as it always was.
    private var licensed: Translation? {
        TranslationRegistry.translation(for: translation).flatMap { $0.isBundled ? nil : $0 }
    }
    /// What the licensed quotes are asked for under: the version, the
    /// network, and the chapters the highlights are in.
    private var licensedAsk: String {
        let chapters = Set(highlights.map(\.range.start.chapter)).sorted().map(String.init)
        return "\(translation.rawValue)/\(model.isOnline)/\(chapters.joined(separator: ","))"
    }

    var body: some View {
        VStack(spacing: 0) {
            // The way back, pinned, in the room's own drawn chevron — the one
            // pushed screen that still wore the system's bar and its glyph,
            // where every other page the room pushes has this (A29).
            HStack(spacing: 0) {
                BackChevron { dismiss() }
                Spacer()
            }
            .padding(.horizontal, 8)
            .frame(height: 52)

            record
        }
        .room()
        .toolbar(.hidden, for: .navigationBar)
        // Keyed on the network as well, so a connection coming back asks
        // again for the chapters that would not come, without a tap — and
        // on the chapters, so a highlight that syncs in from one not yet
        // asked for is quoted too.
        .task(id: licensedAsk) { await bringLicensedChapters() }
    }

    private var record: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 10) {
                    EmberView(scale: reading.handiwork.scale, shape: EmberView.shape(of: reading.id))
                        .scaleEffect(1.6)
                        .padding(.top, 30)
                        .padding(.bottom, 16)
                    Text(book?.name ?? reading.bookID)
                        .font(RibbonType.display(30))
                        .foregroundStyle(Palette.text)
                    SmallCaps(
                        RibbonClock.emberRange(
                            start: reading.startedAt,
                            end: reading.finishedAt ?? reading.startedAt),
                        size: 13)
                    HStack(spacing: -6) {
                        // Who read it, as portraits — and a portrait goes
                        // to its person (S12), while the room is still
                        // yours. A room you have left has no person screen
                        // to go to (A67), so there the faces are only faces.
                        let linked = model.room(reading.roomID) != nil
                        ForEach(model.members(of: Room(id: reading.roomID, createdAt: .now))) { membership in
                            let face = PortraitView(
                                person: model.person(membership.personID),
                                ink: membership.ink,
                                size: 30,
                                image: model.portrait(membership.personID))
                            if linked {
                                NavigationLink(value: PersonRoute(personID: membership.personID, roomID: reading.roomID)) {
                                    face
                                }
                                .buttonStyle(.pressable)
                            } else {
                                face
                            }
                        }
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)

                if notes.isEmpty && highlights.isEmpty {
                    // A book with no notes — possible and not a failure.
                    Text(Copy.straightThrough)
                        .font(RibbonType.ui(15))
                        .foregroundStyle(Palette.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                }

                if !notes.isEmpty {
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(notes) { note in
                            EmberNoteRow(note: note, roomID: reading.roomID, onOpenVerse: onOpenVerse)
                        }
                    }
                    .padding(.horizontal, 24)
                }

                if !highlights.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(highlights) { highlight in
                            QuotedHighlight(
                                highlight: highlight,
                                text: quotedText(highlight.range.start),
                                notHere: wouldNotCome.contains(LicensedChapter(
                                    translation: translation, chapter: highlight.range.start.chapter)),
                                onOpenVerse: onOpenVerse)
                        }
                    }
                    .padding(.horizontal, 24)
                }

                VStack(spacing: 14) {
                    if let onReadAgain {
                        QuietControl(title: Copy.readItAgain) {
                            onReadAgain(reading.bookID)
                        }
                    }
                    // "Make this a book" arrives with the printed keepsake
                    // (§15 horizon).

                    // Off the shelf (I47): the owner's *"we need a way to
                    // remove embers ... with a comfermation"*. For the whole
                    // room, and said so before it happens.
                    if model.room(reading.roomID) != nil {
                        QuietControl(title: Copy.takeOffTheShelf) {
                            let book = Bible.book(id: reading.bookID)?.name ?? reading.bookID
                            takingOff = ConfirmState(question: Copy.takeOffTheShelfQuestion(book), choices: [
                                ConfirmChoice(Copy.takeItOff, destructive: true) {
                                    model.takeOffTheShelf(reading)
                                    dismiss()
                                },
                            ])
                        }
                        .padding(.top, 18)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
            }
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .confirm($takingOff, dismissTitle: Copy.keepIt)
    }

    // MARK: A licensed version's verses

    /// A highlight's verse, in the version the record reads in. A bundled
    /// version's is in the bundle. A licensed one's was looked for there
    /// too, where none of it is, so every NKJV, NIV or NASB reader's record
    /// was a column of bare references (A74): it is this phone's copy of
    /// the chapter now, or the chapter streamed for this screen.
    private func quotedText(_ address: VerseAddress) -> String? {
        guard let licensed else {
            return model.scripture.verseText(address, translation: translation)
        }
        return licensedChapters[LicensedChapter(translation: licensed.id, chapter: address.chapter)]?
            .text(forVerse: address.verse)
    }

    /// The licensed chapters the highlights are in, each asked for once
    /// however many highlights it holds — a long book can have dozens, and
    /// API.Bible counts every call. What this phone holds first, read off
    /// the main thread; then, with a connection, the rest, one at a time.
    ///
    /// Kept, the way the page keeps them, only when the book is the one the
    /// room has open. The cache holds one book a translation, and keeping a
    /// finished one would put out the chapters of the book being read; any
    /// other book's are streamed and kept nowhere.
    ///
    /// What comes arrives rather than appears, on `arrive`, the way the
    /// original words' panel brings in a licensed version — the plain
    /// token, kept under reduce motion, because what it carries is words
    /// fading in. What will not come says so. Never another version's
    /// words in its place: the record reads in yours (A60), and the
    /// Berean's under your reference would be a misquotation.
    private func bringLicensedChapters() async {
        guard let licensed else { return }
        let bookID = reading.bookID
        let wanted = Set(highlights.map(\.range.start.chapter)).sorted()
            .map { LicensedChapter(translation: licensed.id, chapter: $0) }
            .filter { licensedChapters[$0] == nil }
        guard !wanted.isEmpty else { return }

        let store = model.scripture
        let held = await Task.detached(priority: .userInitiated) {
            var held: [LicensedChapter: ScriptureChapter] = [:]
            for key in wanted {
                let address = VerseAddress(bookID: bookID, chapter: key.chapter, verse: 1)
                if let chapter = store.cachedRemoteChapter(address, translation: licensed) {
                    held[key] = chapter
                }
            }
            return held
        }.value
        guard !Task.isCancelled else { return }
        if !held.isEmpty {
            withAnimation(RibbonMotion.arrive) {
                licensedChapters.merge(held) { $1 }
                wouldNotCome.subtract(held.keys)
            }
        }

        let missing = wanted.filter { held[$0] == nil }
        guard !missing.isEmpty else { return }
        guard model.isOnline else {
            withAnimation(RibbonMotion.arrive) { wouldNotCome.formUnion(missing) }
            return
        }
        let open = model.room(of: reading).flatMap { model.openReading(in: $0) }?.bookID == bookID
        for key in missing {
            let address = VerseAddress(bookID: bookID, chapter: key.chapter, verse: 1)
            let chapter: ScriptureChapter?
            if open {
                chapter = await store.ensureRemoteChapter(address, translation: licensed)
            } else {
                chapter = await store.streamRemoteChapter(address, translation: licensed)
            }
            guard !Task.isCancelled else { return }
            withAnimation(RibbonMotion.arrive) {
                if let chapter {
                    licensedChapters[key] = chapter
                    wouldNotCome.remove(key)
                } else {
                    wouldNotCome.insert(key)
                }
            }
        }
    }
}

private struct EmberNoteRow: View {
    @Environment(AppModel.self) private var model
    let note: Note
    let roomID: UUID
    var onOpenVerse: ((VerseAddress) -> Void)?

    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(RibbonMotion.settle) { open.toggle() }
            } label: {
                HStack(spacing: 10) {
                    NoteMark(
                        kind: note.kind,
                        ink: model.membership(of: note.authorID, in: roomID)?.ink ?? .clay,
                        found: true, mine: note.authorID == model.me?.id, pending: false)
                    SmallCaps(note.verse.formatted, size: 12, color: Palette.text.opacity(0.8))
                    Spacer()
                }
                // The whole row answers, a finger's height of it: only the
                // mark and the verse's letters did, and the space between
                // them — most of the row — did nothing.
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                NoteCard(
                    note: note,
                    author: model.person(note.authorID),
                    authorInk: model.membership(of: note.authorID, in: roomID)?.ink ?? .clay,
                    onTakeBack: {}, onEdit: {})
                .padding(.leading, 16)
                // Sharing: plain text only, and only your own words or the
                // verse itself — never someone else's note (S11).
                if note.authorID == model.me?.id, let body = note.body {
                    ShareLink(item: Copy.sharedNote(note.verse.formatted, body)) {
                        SmallCaps(Copy.share, size: 11)
                    }
                    .padding(.leading, 16)
                }
            }
        }
    }
}

private struct QuotedHighlight: View {
    let highlight: Highlight
    /// The verse in the version the record reads in, worked out by the
    /// record (A74). Nil while a licensed chapter is on its way, and when
    /// it will not come.
    let text: String?
    /// Its chapter would not come: the quote's place says so, quietly, in
    /// the words the original words' panel uses for the same thing, rather
    /// than leaving the reference standing alone as though nothing had been
    /// marked there.
    let notHere: Bool
    var onOpenVerse: ((VerseAddress) -> Void)?

    var body: some View {
        if let onOpenVerse {
            Button {
                onOpenVerse(highlight.range.start)
            } label: {
                quote
            }
            .buttonStyle(.plain)
        } else {
            quote
                .accessibilityElement(children: .combine)
        }
    }

    private var quote: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let text {
                Text(text)
                    .font(RibbonType.scripture(15))
                    .foregroundStyle(Palette.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .background(highlight.ink.color.opacity(Palette.highlightWash), in: RoundedRectangle(cornerRadius: 6))
                    .transition(.opacity)
            } else if notHere {
                Text(Copy.originalNotOnThisPhone)
                    .font(RibbonType.ui(14))
                    .foregroundStyle(Palette.muted)
                    .transition(.opacity)
            }
            SmallCaps(highlight.range.formatted, size: 11)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// The books of rooms you are no longer in (I47), from the shelf: their
/// jar, and each book in it, the latest first — its ember, its name and
/// when it was read — opening its record. Its verses are quoted, not
/// offered: there is no room to open them in. Reading it again begins it
/// in the room the chooser is for.
struct ElsewhereShelfScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var onReadAgain: (String) -> Void

    var body: some View {
        let books = model.booksFromElsewhere
        RibbonScreen(title: Copy.readBeforeElsewhere, lede: Copy.readBeforeElsewhereLede, onBack: { dismiss() }) {
            VStack(alignment: .leading, spacing: 14) {
                JarView(embers: books.map(JarEmber.init), width: 140)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 12)
                ForEach(books.reversed()) { reading in
                    let name = Bible.book(id: reading.bookID)?.name ?? reading.bookID
                    NavigationLink {
                        EmberRecordScreen(reading: reading, onOpenVerse: nil, onReadAgain: onReadAgain)
                    } label: {
                        HStack(spacing: 14) {
                            EmberView(scale: .small, shape: EmberView.shape(of: reading.id))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(name)
                                    .font(RibbonType.display(20))
                                    .foregroundStyle(Palette.text)
                                SmallCaps(
                                    RibbonClock.emberRange(
                                        start: reading.startedAt,
                                        end: reading.finishedAt ?? reading.startedAt),
                                    size: 11)
                            }
                            Spacer(minLength: 0)
                            Chevron()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
