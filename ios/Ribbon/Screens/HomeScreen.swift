import SwiftUI
import RibbonCore

// Home (I48): your open book. Its colour, its name, your ribbon and theirs
// hanging in it, the first lines of where you are, and one button. Under it
// what is new since you were last here, and the fire.

struct HomeScreen: View {
    @Environment(AppModel.self) private var model
    let room: Room
    var ribbonAway: Bool
    var onOpen: (Reading, ReadingPlace?) -> Void
    var onRibbon: (Reading, CGRect) -> Void
    var onChooseRoom: () -> Void
    var onSettings: () -> Void
    var onRoom: () -> Void
    var onBooks: () -> Void
    var onLight: (Bool) -> Void

    @State private var clothHeight: CGFloat = 600
    @State private var showFire = false
    @State private var showInvite = false
    @State private var showInk = false
    @State private var catchingUp: CatchingUp?

    /// What there was when it was opened: it does not change underfoot.
    private struct CatchingUp: Identifiable {
        let id = UUID()
        let left: [LeftForYou]
    }

    private var reading: Reading? { model.openReading(in: room) }

    var body: some View {
        GeometryReader { outer in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        if let reading {
                            OpenBook(
                                room: room, reading: reading,
                                safeTop: outer.safeAreaInsets.top, height: outer.size.height,
                                ribbonAway: ribbonAway,
                                onOpen: onOpen, onRibbon: onRibbon,
                                onChooseRoom: onChooseRoom, onSettings: onSettings)
                                .id(reading.id)
                        } else {
                            NoBook(
                                room: room, safeTop: outer.safeAreaInsets.top,
                                onStart: { bookID in onOpen(model.reading(of: bookID, in: room), nil) },
                                onBooks: onBooks, onChooseRoom: onChooseRoom, onSettings: onSettings)
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { clothHeight = $0 }

                    rows
                        .padding(.horizontal, PageInk.margin)
                        .padding(.top, 8)
                        .padding(.bottom, 32)
                        .readableColumn()
                }
            }
            .scrollIndicators(.hidden)
            .modifier(ClothUnderClock(clothHeight: clothHeight, onLight: onLight))
            .ignoresSafeArea(edges: .top)
        }
        .sheet(isPresented: $showFire) {
            if let reading { FireSheet(room: room, reading: reading) }
        }
        .sheet(isPresented: $showInvite) { InviteSheet(room: room) }
        .sheet(isPresented: $showInk) { InkPickerSheet(room: room) }
        .fullScreenCover(item: $catchingUp) { one in
            CatchUpScreen(room: room, left: one.left, onOpen: onOpen)
        }
    }

    // MARK: Under the cloth

    @ViewBuilder
    private var rows: some View {
        let people = model.members(of: room).count
        VStack(alignment: .leading, spacing: 0) {
            if room.isPaused {
                Text(Copy.roomPaused)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
                    .padding(.vertical, 20)
            } else {
                if let reading {
                    waiting(reading)
                    if people > 1, model.mayExchange(in: room) { TonightRow(room: room) }
                    let state = model.fireState(of: reading)
                    Button { showFire = true } label: {
                        PageRow(Copy.fireTitle(state), detail: Copy.fireDetail(state, people: people)) {
                            CampfireGlyph(state: state, scale: .medium, height: 44)
                                .frame(width: 48, height: 48)
                        }
                    }
                    .buttonStyle(.pressable)
                }
                if model.inkIsIdentity(in: room), model.myMembership(in: room)?.ink == nil {
                    Button { showInk = true } label: {
                        PageRow(Copy.pickAnInk) {
                            LogoRibbon().fill(Palette.text.opacity(0.5)).frame(width: 16, height: 36)
                                .frame(width: 48)
                        }
                    }
                    .buttonStyle(.pressable)
                }
                if !model.knocks(on: room).isEmpty {
                    Button(action: onRoom) {
                        PageRow(Copy.someoneAsked) { RowDisc(symbol: "hand.wave", color: Palette.text) }
                    }
                    .buttonStyle(.pressable)
                }
                if people == 1, model.remote != nil, model.mayLetIn(room) {
                    let out = model.hasLiveInvite(room)
                    Button { showInvite = true } label: {
                        PageRow(
                            out ? Copy.inviteIsOut : Copy.inviteToRead,
                            detail: out ? Copy.sendItAgainDetail : Copy.inviteToReadDetail
                        ) { RowDisc(symbol: "paperplane", color: Palette.chartreuse) }
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
    }

    /// What has been left since: notes, by whoever left them, and a card
    /// everybody has answered. Names, never a number.
    @ViewBuilder
    private func waiting(_ reading: Reading) -> some View {
        let left = model.leftForMe(in: room)
        if let first = left.first {
            let names = left.compactMap { model.otherName($0.personID) }
                .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            Button { catchingUp = CatchingUp(left: left) } label: {
                PageRow(Copy.catchUpWith(Array(names.prefix(3))), detail: Copy.catchUpDetail) {
                    RowDisc(symbol: "text.bubble", color: model.ribbonInk(of: first.personID, in: room).color)
                }
            }
            .buttonStyle(.pressable)
        }
        if let card = model.state.cards
            .filter({ $0.readingID == reading.id && $0.state == .open })
            .max(by: { ($0.openedAt ?? .distantPast) < ($1.openedAt ?? .distantPast) }) {
            Button { onOpen(reading, .card(chapter: card.chapter)) } label: {
                PageRow(
                    Copy.answersAreIn,
                    detail: Copy.openTheCard(VerseAddress(bookID: reading.bookID, chapter: card.chapter, verse: 1).chapterFormatted)
                ) { RowDisc(symbol: "rectangle.on.rectangle", color: Palette.chartreuse) }
            }
            .buttonStyle(.pressable)
        }
    }
}

/// A row's mark: a disc in somebody's colour, with what it is on it.
struct RowDisc: View {
    var symbol: String
    var color: Color
    var ink = BookCloth.ink
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(ink)
            .frame(width: 48, height: 48)
            .background(Circle().fill(color))
            .accessibilityHidden(true)
    }
}

/// The line across the top of a cloth: who you are reading with, and the
/// way to Settings.
private struct ClothHead: View {
    @Environment(AppModel.self) private var model
    let room: Room
    var onChooseRoom: () -> Void
    var onSettings: () -> Void

    var body: some View {
        HStack(alignment: .center) {
            Button(action: onChooseRoom) {
                HStack(spacing: 8) {
                    Text(model.spokenName(of: room))
                        .font(RibbonType.uiMedium(18))
                        .lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(BookCloth.ink)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityHint(Copy.changeWhoYoureReadingWith)
            Spacer(minLength: 110)
            RoundControl(symbol: "slider.horizontal.3", label: Copy.settings, tone: .cloth, action: onSettings)
        }
    }
}

// MARK: - The open book

private struct OpenBook: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let room: Room
    let reading: Reading
    var safeTop: CGFloat
    var height: CGFloat
    var ribbonAway: Bool
    var onOpen: (Reading, ReadingPlace?) -> Void
    var onRibbon: (Reading, CGRect) -> Void
    var onChooseRoom: () -> Void
    var onSettings: () -> Void

    @State private var ribbonFrame: CGRect = .zero
    /// The ribbon followed down by the finger that pulls it.
    @State private var pulled: CGFloat = 0
    /// A licensed version's chapter, fetched as the book would fetch it.
    @State private var fetched: ScriptureChapter?

    private var mine: VerseAddress { model.myPosition(in: reading) }
    private var started: Bool {
        model.state.positions.contains { $0.readingID == reading.id && $0.personID == model.me?.id }
    }
    private var here: PresentPerson? {
        room.isPaused ? nil : model.presentPeople.first {
            $0.id != model.me?.id && !$0.isIdle
                // In a book this phone can open, or not saying where.
                && ($0.position == nil || model.reading(with: $0, in: room) != nil)
        }
    }

    var body: some View {
        let book = Bible.book(id: reading.bookID)
        let title = OriginalTitle.of(reading.bookID)
        VStack(alignment: .leading, spacing: 0) {
            ClothHead(room: room, onChooseRoom: onChooseRoom, onSettings: onSettings)
                .padding(.top, safeTop + 8)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    heading(book)
                    Spacer(minLength: 0)
                    original(title, size: 40)
                }
                VStack(alignment: .leading, spacing: 4) {
                    heading(book)
                    original(title, size: 24)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(book?.chapterHeading(mine.chapter) ?? "")
                        .font(RibbonType.displayMedium(40))
                        .minimumScaleFactor(0.6)
                        .fixedSize(horizontal: false, vertical: true)
                    original(title, size: 22)
                }
            }
            .padding(.top, 40)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            if let line = whereTheyAre {
                Text(line)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(BookCloth.quiet)
                    .padding(.top, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }

            opening
                .padding(.top, 24)

            VStack(alignment: .leading, spacing: 4) {
                Bookplate(title: action, tone: .cloth, dot: here.map { model.ribbonInk(of: $0.id, in: room).color }) {
                    guard let here else { return onOpen(reading, nil) }
                    // Opened in their book, at their place, and kept with
                    // them, as tapping their face in the book does. Unless
                    // they are with you already: two pages each following
                    // the other have nobody to go after.
                    if !model.isWithMe(here) { model.followingPersonID = here.id }
                    onOpen(model.reading(with: here, in: room) ?? reading, nil)
                }
                if let other = otherWay {
                    PlainPlate(title: other.title, tone: .cloth) { onOpen(reading, other.place) }
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .foregroundStyle(BookCloth.ink)
        .padding(.horizontal, PageInk.margin)
        .readableColumn()
        .cloth(BookCloth.color(reading.bookID))
        .overlay(alignment: .top) { ribbons }
        .task(id: "\(mine.chapterFormatted)/\(model.words(room: room).rawValue)") {
            fetched = nil
            let words = model.words(room: room)
            guard model.scripture.chapter(mine, translation: words) == nil,
                  let licensed = TranslationRegistry.translation(for: words), !licensed.isBundled
            else { return }
            fetched = await model.scripture.ensureRemoteChapter(mine, translation: licensed)
        }
    }

    private func heading(_ book: BibleBook?) -> some View {
        Text(book?.chapterHeading(mine.chapter) ?? reading.bookID)
            .font(RibbonType.displayMedium(56))
            .lineLimit(1)
            .fixedSize()
    }

    private func original(_ title: (text: String, hebrew: Bool), size: CGFloat) -> some View {
        Text(title.text)
            .font(RibbonType.original(size, hebrew: title.hebrew))
            .lineLimit(1)
            .fixedSize()
            .accessibilityHidden(true)
    }

    /// Where the others are, in a line.
    private var whereTheyAre: String? {
        guard !room.isPaused else { return nil }
        if let here {
            // Which book, too: the button goes to theirs, and the cloth it
            // sits on is yours.
            guard let there = here.position else { return Copy.isReadingNow(firstName(here.name)) }
            return Copy.isReadingNow(firstName(here.name), there.chapterFormatted)
        }
        let others = model.state.positions
            .filter { $0.readingID == reading.id && $0.personID != model.me?.id }
            .sorted { $0.updatedAt > $1.updatedAt }
        guard let last = others.first, let person = model.person(last.personID) else { return nil }
        let place = VerseAddress(bookID: reading.bookID, chapter: last.chapter, verse: last.verse)
        return Copy.isAt(firstName(person.name), place.formatted)
    }

    private var action: String {
        if let here { return Copy.readWithNow(firstName(here.name)) }
        if started { return Copy.keepReading }
        return Copy.startBook(Bible.book(id: reading.bookID)?.name ?? reading.bookID)
    }

    /// The other thing you might do: your own place, when the button goes
    /// to theirs, or the ribbon, when it is somewhere else.
    private var otherWay: (title: String, place: ReadingPlace?)? {
        if let here {
            // They are with you: the button opens your place as it is.
            if model.isWithMe(here), model.reading(with: here, in: room).map({ $0.id == reading.id }) ?? true { return nil }
            return (Copy.orOpenMyPlace("\(mine.chapter):\(mine.verse)"), nil)
        }
        guard let ribbon = model.ribbonWorthOffering(in: reading) else { return nil }
        let place = VerseAddress(bookID: reading.bookID, chapter: ribbon.chapter, verse: ribbon.verse)
        let who = ribbon.personID == model.me?.id ? nil : model.person(ribbon.personID).map { firstName($0.name) }
        return (Copy.orOpenTheRibbon(who, "\(ribbon.chapter):\(ribbon.verse)"), .verse(place))
    }

    // MARK: The first lines

    /// The page as it is where you left it, going under the button.
    @ViewBuilder
    private var opening: some View {
        let chapter = model.scripture.chapter(mine, translation: model.words(room: room)) ?? fetched
        // What the screen has left for it once everything else is set: five
        // lines on most phones, two on the smallest.
        let tall = min(210, max(70, height - 480))
        if let chapter {
            let texts = chapter.ownTexts()
            let verses = chapter.verseNumbers.filter { $0 >= mine.verse }.prefix(6)
            Self.set(Array(verses), texts)
            .font(RibbonType.scripture(22))
            .lineSpacing(7)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(height: tall, alignment: .top)
            .clipped()
            .mask {
                LinearGradient(
                    stops: [.init(color: .black, location: 0.55), .init(color: .clear, location: 1)],
                    startPoint: .top, endPoint: .bottom)
            }
            .contentShape(Rectangle())
            .onTapGesture { onOpen(reading, nil) }
            .accessibilityHidden(true)
        } else {
            Color.clear.frame(height: 40)
        }
    }

    /// The verses run on, each with its number raised before it.
    private static func set(_ verses: [Int], _ texts: [Int: String]) -> Text {
        var said = AttributedString()
        for verse in verses {
            var number = AttributedString("\(verse) ")
            number.font = RibbonType.ui(14)
            number.baselineOffset = 9
            said += number
            said += AttributedString((texts[verse] ?? "").trimmingCharacters(in: .whitespacesAndNewlines) + " ")
        }
        return Text(said)
    }

    // MARK: The ribbons

    /// Yours, and beside it theirs, from the top of the screen. Yours is the
    /// way in: tap it or pull it down, and it goes with you into the book.
    private var ribbons: some View {
        let others = model.members(of: room).filter { $0.personID != model.me?.id }.prefix(2)
        return HStack(alignment: .top, spacing: 4) {
            PersonRibbon(
                ink: model.me.map { model.ribbonInk(of: $0.id, in: room) } ?? .indigo,
                letter: model.me?.monogram ?? "", length: safeTop + 46 + pulled)
                .opacity(ribbonAway ? 0 : 1)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { ribbonFrame = $0 }
                .contentShape(Rectangle().inset(by: -8))
                .onTapGesture { onRibbon(reading, ribbonFrame) }
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { value in
                            guard !reduceMotion else { return }
                            // It gives as cloth does, less the further it is
                            // pulled.
                            pulled = 90 * (1 - exp(-max(0, value.translation.height) / 90))
                        }
                        .onEnded { value in
                            if value.translation.height > 44 || value.velocity.height > 500 {
                                onRibbon(reading, ribbonFrame)
                            }
                            withAnimation(RibbonMotion.letGo) { pulled = 0 }
                        })
                .accessibilityHidden(true)
            ForEach(Array(others.enumerated()), id: \.element.id) { index, member in
                PersonRibbon(
                    ink: model.ribbonInk(of: member.personID, in: room),
                    letter: model.person(member.personID)?.monogram ?? "",
                    length: safeTop + 62 - CGFloat(index) * 24, delay: 0.09 * Double(index + 1))
                    .allowsHitTesting(false)
            }
        }
        // Clear of the clock, and between the two controls.
        .offset(x: 44)
    }
}

// MARK: - No book yet

private struct NoBook: View {
    let room: Room
    var safeTop: CGFloat
    var onStart: (String) -> Void
    var onBooks: () -> Void
    var onChooseRoom: () -> Void
    var onSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ClothHead(room: room, onChooseRoom: onChooseRoom, onSettings: onSettings)
                    .padding(.top, safeTop + 8)
                Text(Copy.whatWillYouRead)
                    .font(RibbonType.displayMedium(40))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 56)
                    .accessibilityAddTraits(.isHeader)
                Text(Copy.whatWillYouReadBody)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(BookCloth.quiet)
                    .padding(.top, 8)
                Bookplate(title: Copy.chooseABook, tone: .cloth, action: onBooks)
                    .padding(.top, 32)
                    .padding(.bottom, 12)
            }
            .foregroundStyle(BookCloth.ink)
            .padding(.horizontal, PageInk.margin)
            .readableColumn()
            .cloth(Color(hex: "E8DBB9"))

            GoodPlaces(onChoose: onStart)
                .padding(.top, 28)
                .padding(.bottom, 12)
        }
    }
}

/// Good places to begin, as covers, each with why.
struct GoodPlaces: View {
    var chosen: String?
    var onChoose: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.ifYoureNotSure)
                .font(RibbonType.ui(16))
                .foregroundStyle(PageInk.muted)
                .padding(.horizontal, PageInk.margin)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(["RUT", "MRK", "JHN", "PHP", "PSA"], id: \.self) { id in
                        Button { onChoose(id) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                BookCover(bookID: id, width: 124, height: 124)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .strokeBorder(Palette.chartreuse, lineWidth: 2)
                                            .padding(-5)
                                            .opacity(chosen == id ? 1 : 0)
                                    }
                                Text(Bible.book(id: id)?.name ?? "")
                                    .font(RibbonType.uiMedium(18))
                                    .foregroundStyle(Palette.text)
                                    .padding(.top, 4)
                                Text(Copy.whyStart[id] ?? "")
                                    .font(RibbonType.ui(16))
                                    .foregroundStyle(PageInk.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .multilineTextAlignment(.leading)
                            .frame(width: 124, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressable)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(chosen == id ? [.isSelected] : [])
                    }
                }
                .padding(.horizontal, PageInk.margin)
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
        }
    }
}

// MARK: - The fire

/// The fire, close to: what it is, and today as a quiet day.
struct FireSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let room: Room
    let reading: Reading
    @State private var shakenAt: Date?

    var body: some View {
        let state = model.fireState(of: reading)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CampfireView(
                    state: state, scale: reading.handiwork.scale,
                    coalDepth: reading.handiwork.coalDepth, dimmed: !model.isOnline)
                    .modifier(Shaken(since: shakenAt, still: reduceMotion))
                    .frame(maxWidth: .infinity)
                    .frame(height: 220, alignment: .bottom)
                    .padding(.top, 24)
                Text(Copy.fireTitle(state))
                    .font(RibbonType.displayMedium(28))
                    .foregroundStyle(Palette.text)
                    .padding(.top, 20)
                    .accessibilityAddTraits(.isHeader)
                Text(Copy.fireExplained)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                QuietDayHold(marked: model.markedQuietDayToday(in: room)) {
                    model.markQuietDay(in: room)
                }
                .padding(.top, 28)
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .room()
        .presentationBackground(Palette.ground)
        .presentationDetents([.fraction(0.72), .large])
        .presentationDragIndicator(.visible)
        .onReceive(NotificationCenter.default.publisher(for: .ribbonShaken)) { _ in shakenAt = .now }
    }
}
