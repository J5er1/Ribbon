import SwiftUI
import RibbonCore

// Together (I48): the people. Their ribbons, large, with their letters on
// them; where each of them is; the tap on the shoulder, held; and what you
// have finished together.

struct TogetherScreen: View {
    @Environment(AppModel.self) private var model
    let room: Room
    var onRoom: () -> Void
    var onSettings: () -> Void
    var onLight: (Bool) -> Void

    @State private var clothHeight: CGFloat = 420
    @State private var inviting = false

    var body: some View {
        let others = model.members(of: room).filter { $0.personID != model.me?.id }
        GeometryReader { outer in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    head(others, safeTop: outer.safeAreaInsets.top)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { clothHeight = $0 }
                    VStack(alignment: .leading, spacing: 0) {
                        if !model.knocks(on: room).isEmpty {
                            Button(action: onRoom) {
                                PageRow(Copy.someoneAsked) { RowDisc(symbol: "hand.wave", color: Palette.text) }
                            }
                            .buttonStyle(.pressable)
                        }
                        // Who came in on a link, said here as well as on the
                        // lock screen, which may be turned off (A79).
                        ForEach(model.newArrivals(in: room)) { arrival in
                            NavigationLink(value: PersonRoute(personID: arrival.personID, roomID: room.id)) {
                                PageRow(
                                    Copy.justJoined(firstName(model.person(arrival.personID)?.name ?? Copy.someone)),
                                    detail: Copy.justJoinedDetail
                                ) { RowDisc(symbol: "person.badge.plus", color: Palette.text) }
                            }
                            .buttonStyle(.pressable)
                        }
                        ForEach(model.roomsYouWereLetInto) { there in
                            Button { model.switchRoom(to: there.id) } label: {
                                PageRow(Copy.youreIn(model.displayName(of: there)), detail: Copy.youreInDetail) {
                                    RowDisc(symbol: "checkmark", color: Palette.chartreuse)
                                }
                            }
                            .buttonStyle(.pressable)
                        }
                        ForEach(model.members(of: room)) { member in
                            NavigationLink(value: PersonRoute(personID: member.personID, roomID: room.id)) {
                                person(member)
                            }
                            .buttonStyle(.pressable)
                        }
                        if !others.isEmpty, model.remote != nil, !model.isFull(room), model.mayLetIn(room) {
                            Button { inviting = true } label: {
                                PageRow(Copy.inviteAnother) { RowDisc(symbol: "plus", color: PageInk.field, ink: Palette.text) }
                            }
                            .buttonStyle(.pressable)
                        }
                        if model.mayExchange(in: room) {
                            PrayerSection(room: room).padding(.top, 36)
                        }
                        finished(alone: others.isEmpty)
                            .padding(.top, 36)
                        Button(action: onRoom) {
                            PageRow(Copy.aboutThisRoom, detail: Copy.aboutThisRoomDetail)
                        }
                        .buttonStyle(.pressable)
                        .padding(.top, 28)
                    }
                    .padding(.horizontal, PageInk.margin)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                    .readableColumn()
                }
            }
            .scrollIndicators(.hidden)
            .modifier(ClothUnderClock(clothHeight: clothHeight, onLight: onLight))
            .ignoresSafeArea(edges: .top)
        }
        .sheet(isPresented: $inviting) { InviteSheet(room: room) }
    }

    // MARK: The cloth

    private static let lengths: [CGFloat] = [132, 160, 116, 148, 124, 154]

    private func head(_ others: [Membership], safeTop: CGFloat) -> some View {
        let members = model.members(of: room)
        // Six hang; a bigger group is all there in the list under them.
        let hung = Array(members.prefix(6))
        // Narrower as there are more, and always clear of the settings.
        let wide: CGFloat = hung.count > 5 ? 34 : hung.count > 4 ? 40 : hung.count == 3 ? 44 : 56
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: hung.count > 4 ? 10 : 16) {
                ForEach(Array(hung.enumerated()), id: \.element.id) { index, member in
                    PersonRibbon(
                        ink: model.ribbonInk(of: member.personID, in: room),
                        letter: model.person(member.personID)?.monogram ?? "",
                        width: wide, length: safeTop + Self.lengths[index],
                        delay: Double(index) * 0.09)
                }
            }
            // Up to three hang between the clock and the battery, as they do
            // on the group's own page (I49); more need the whole width.
            .frame(maxWidth: .infinity, alignment: hung.count > 3 ? .leading : .center)
            .frame(height: safeTop + 172, alignment: .top)
            Text(model.spokenName(of: room))
                .font(RibbonType.displayMedium(40))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8)
            if others.isEmpty {
                Text(Copy.onYourOwnBody)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(BookCloth.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                if model.remote != nil, model.mayLetIn(room) {
                    Bookplate(
                        title: model.hasLiveInvite(room) ? Copy.sendItAgainDetail : Copy.inviteAnother,
                        tone: .cloth) { inviting = true }
                        .padding(.top, 24)
                }
            } else {
                if let here = model.presentPeople.first(where: { $0.id != model.me?.id && !$0.isIdle }), !room.isPaused {
                    Text(Copy.isReadingNow(firstName(here.name)))
                        .font(RibbonType.ui(18))
                        .foregroundStyle(BookCloth.quiet)
                        .padding(.top, 6)
                }
                // With one other, it is theirs; with more, each has it on
                // their own page.
                if others.count == 1, let person = model.person(others[0].personID) {
                    ThinkingOfThem(person: person, ink: model.ribbonInk(of: person.id, in: room))
                        .padding(.top, 24)
                }
            }
        }
        .foregroundStyle(BookCloth.ink)
        .padding(.horizontal, PageInk.margin)
        .padding(.bottom, 12)
        .readableColumn()
        .cloth(BookCloth.color(model.openReading(in: room)?.bookID ?? "RUT"))
        .overlay(alignment: .topTrailing) {
            RoundControl(symbol: "slider.horizontal.3", label: Copy.settings, tone: .cloth, action: onSettings)
                .padding(.trailing, PageInk.margin)
                .padding(.top, safeTop + 8)
        }
    }

    // MARK: The people

    private func person(_ member: Membership) -> some View {
        let isMe = member.personID == model.me?.id
        let person = model.person(member.personID)
        return PageRow(
            isMe ? Copy.you : person?.name ?? Copy.someone,
            detail: whereabouts(member.personID)
        ) {
            PortraitView(
                person: person, ink: model.ribbonInk(of: member.personID, in: room),
                size: 48, image: model.portrait(member.personID))
                // The row says the name; said here too, it was read twice.
                .accessibilityHidden(true)
        }
    }

    private func whereabouts(_ id: UUID) -> String? {
        if !room.isPaused, let here = model.presentPeople.first(where: { $0.id == id }), id != model.me?.id {
            return here.isIdle ? Copy.hereButStill
                : here.position.map { "\(Copy.readingNow), \($0.chapterFormatted)" } ?? Copy.readingNow
        }
        guard let reading = model.openReading(in: room) else { return Copy.betweenYourBooks }
        guard let position = model.state.positions.first(where: { $0.readingID == reading.id && $0.personID == id })
        else {
            return id == model.me?.id ? Copy.youStart
                : Copy.notStarted(Bible.book(id: reading.bookID)?.name ?? reading.bookID)
        }
        return VerseAddress(bookID: reading.bookID, chapter: position.chapter, verse: position.verse).formatted
    }

    // MARK: What you've finished

    private func finished(alone: Bool) -> some View {
        let books = model.shelf(of: room)
        return VStack(alignment: .leading, spacing: 16) {
            Text(alone ? Copy.finishedTitle : Copy.finishedTogetherTitle)
                .font(RibbonType.displayMedium(22))
                .foregroundStyle(Palette.text)
                .accessibilityAddTraits(.isHeader)
            if books.isEmpty {
                Text(Copy.nothingFinished)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 14) {
                        ForEach(books.reversed().prefix(8)) { reading in
                            NavigationLink(value: reading.id) {
                                BookCover(bookID: reading.bookID, width: 92, height: 132)
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel(Bible.book(id: reading.bookID)?.name ?? reading.bookID)
                        }
                    }
                    .padding(.horizontal, PageInk.margin)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -PageInk.margin)
                NavigationLink(value: JarRoute(roomID: room.id)) {
                    PageRow(Copy.seeThemAll) {
                        EmberView(scale: .small).scaleEffect(0.7).frame(width: 40, height: 36)
                    }
                }
                .buttonStyle(.pressable)
            }
        }
    }
}

/// The tap on the shoulder (§4.3), as a thing to hold: their colour fills
/// the plate, and when it is full it has gone. One tap, for a screen
/// reader. It sends no words and expects none back.
struct ThinkingOfThem: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var person: Person
    var ink: Ink

    @State private var fill: CGFloat = 0
    @State private var sent = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
        let name = firstName(person.name)
        VStack(alignment: .leading, spacing: 2) {
            Text(sent ? Copy.toldThinking(name) : Copy.tellThinking(name))
                .font(RibbonType.uiMedium(18))
            Text(sent ? Copy.thinkingOfYouSub : Copy.holdToSend)
                .font(RibbonType.ui(16))
                .foregroundStyle(BookCloth.quiet)
        }
        .foregroundStyle(BookCloth.ink)
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .background(alignment: .leading) {
            GeometryReader { proxy in
                Rectangle().fill(ink.color).frame(width: proxy.size.width * fill)
            }
            .clipShape(shape)
        }
        .overlay { shape.strokeBorder(BookCloth.ink.opacity(0.3), lineWidth: 1.5) }
        .contentShape(shape)
        .onLongPressGesture(minimumDuration: 0.7, maximumDistance: 24) {
            send()
        } onPressingChanged: { pressing in
            guard !sent else { return }
            if pressing {
                Haptics.shared.beginThinkingOfYouHold()
                if reduceMotion { fill = 1 } else { withAnimation(RibbonMotion.inkFill) { fill = 1 } }
            } else {
                Haptics.shared.cancelThinkingOfYouHold()
                withAnimation(RibbonMotion.release) { fill = 0 }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { send() }
    }

    private func send() {
        guard !sent else { return }
        Haptics.shared.completeThinkingOfYouHold()
        model.thinkOf(person.id)
        sent = true
        fill = 1
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.4))
            withAnimation(RibbonMotion.settle) {
                fill = 0
                sent = false
            }
        }
    }
}

// MARK: - Who you're reading with

/// Every group you read in, each with its people's ribbons, its book and
/// your place in it; and the two ways to another.
struct ReadingWithSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var naming = false
    @State private var made: Room?
    @State private var pasting = false
    @State private var pasted = ""
    @State private var missed = false
    /// An invite waiting for this sheet to go: the join arrives after it.
    @State private var token: UUID?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.readingWith)
                    .font(RibbonType.displayMedium(28))
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 36)
                    .padding(.bottom, 8)
                ForEach(model.state.rooms) { room in
                    Button {
                        if room.id != model.currentRoom?.id { model.switchRoom(to: room.id) }
                        dismiss()
                    } label: { row(room) }
                        .buttonStyle(.pressable)
                }
                Button { naming = true } label: {
                    PageRow(Copy.readWithSomeoneElse, detail: Copy.readWithSomeoneElseDetail, leads: false) {
                        RowDisc(symbol: "plus", color: Palette.chartreuse)
                    }
                }
                .buttonStyle(.pressable)
                if pasting {
                    VStack(alignment: .leading, spacing: 8) {
                        CentredTextField(
                            text: $pasted, prompt: Copy.pasteInvitePrompt, submitLabel: .go,
                            centred: false, onSubmit: accept)
                            .onChange(of: pasted) { _, text in
                                missed = false
                                if AppModel.inviteToken(fromPasted: text) != nil { accept() }
                            }
                        if missed {
                            Text(Copy.thatLinkIsntAnInvite)
                                .font(RibbonType.ui(16))
                                .foregroundStyle(PageInk.muted)
                        }
                    }
                    .padding(.top, 16)
                } else {
                    PlainPlate(title: Copy.iHaveAnInvite) { pasting = true }
                        .padding(.horizontal, -20)
                        .padding(.top, 8)
                }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .room()
        .presentationBackground(Palette.ground)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $naming, onDismiss: { if made != nil { dismiss() } }) {
            NewRoomSheet { room in made = room }
        }
        .onDisappear {
            if let token { model.pendingInvite = PendingInvite(token: token) }
        }
    }

    private func accept() {
        guard let found = AppModel.inviteToken(fromPasted: pasted) else {
            missed = !pasted.trimmingCharacters(in: .whitespaces).isEmpty
            return
        }
        token = found
        dismiss()
    }

    private func row(_ room: Room) -> some View {
        let here = room.id == model.currentRoom?.id
        let reading = model.openReading(in: room)
        return HStack(spacing: 14) {
            HStack(alignment: .top, spacing: 3) {
                ForEach(Array(model.members(of: room).prefix(4).enumerated()), id: \.element.id) { index, member in
                    LogoRibbon()
                        .fill(model.ribbonInk(of: member.personID, in: room).color)
                        .frame(width: 10, height: index.isMultiple(of: 2) ? 44 : 34)
                }
            }
            .frame(width: 48, height: 48, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.spokenName(of: room))
                    .font(RibbonType.uiMedium(18))
                    .foregroundStyle(Palette.text)
                Text(reading.map { model.myPosition(in: $0).chapterFormatted } ?? Copy.nothingOpen)
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if here {
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.chartreuse)
            }
        }
        .padding(.vertical, 12)
        .frame(minHeight: 72)
        .overlay(alignment: .bottom) { HairlineRule() }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(here ? [.isSelected] : [])
    }
}
