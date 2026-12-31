import SwiftUI
import PhotosUI
import RibbonCore

// Coming in (I48). One scene from the first screen to the last: a Bible's
// cloth with your ribbon in it, which stays where it is while the words
// under it change. Your ribbon falls when you say who you are; the others'
// fall when you say who you read with; the cloth takes the colour of the
// book you choose. The words that are leaving have gone before the next
// arrive, and nothing dissolves through anything.
//
// Who you read with is the one real decision, and is made as one: a card
// held up at a time, and a button that says the choice.

struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onDone: () -> Void

    enum Step: Equatable {
        case welcome, invited, signIn, ribbon, who, them, begin, send, practice
        case join(UUID)
    }

    enum Company: Int, CaseIterable, Hashable {
        case one, group, youth, alone

        var title: String {
            switch self {
            case .one: Copy.withOne
            case .group: Copy.withGroup
            case .youth: Copy.withYouth
            case .alone: Copy.withNobody
            }
        }
        var detail: String {
            switch self {
            case .one: Copy.withOneBody
            case .group: Copy.withGroupBody
            case .youth: Copy.withYouthBody
            case .alone: Copy.withNobodyBody
            }
        }
        var button: String {
            switch self {
            case .one: Copy.withOneButton
            case .group: Copy.withGroupButton
            case .youth: Copy.withYouthButton
            case .alone: Copy.withNobodyButton
            }
        }
        var door: RoomDoor {
            switch self {
            case .one, .alone: .one
            case .group: .ask
            case .youth: .leader
            }
        }
        /// How many ribbons hang with yours, on its card.
        var others: Int {
            switch self {
            case .one: 1
            case .group: 4
            case .youth: 6
            case .alone: 0
            }
        }
        var photo: String {
            switch self {
            case .one: "WelcomeOne"
            case .group: "WelcomeGroup"
            case .youth: "WelcomeYouth"
            case .alone: "WelcomeAlone"
            }
        }
    }

    @State private var step = Step.welcome
    @State private var name = ""
    @State private var ink = Ink.indigo
    @State private var portraitItem: PhotosPickerItem?
    @State private var portrait: Data?
    @State private var company: Company? = .one
    @State private var theirs = ""
    @State private var place: VerseAddress?
    @State private var choosingPlace = false
    @State private var pasted = ""
    @State private var missed = false
    /// The name has gone to the model. A second tap while that is under way
    /// must not make a second person.
    @State private var committing = false
    @State private var invite: Invite?
    @State private var held = false
    @State private var marked: Ink?
    @FocusState private var typing: Bool

    init(onDone: @escaping () -> Void) { self.onDone = onDone }

#if DEBUG
    /// Opened part of the way along, for a picture of it (`SampleScene`).
    init(sample: Step, onDone: @escaping () -> Void) {
        self.onDone = onDone
        _step = State(initialValue: sample)
        guard sample != .welcome else { return }
        _name = State(initialValue: "Daniel")
        guard sample != .ribbon else { return }
        _theirs = State(initialValue: "Maya")
        guard sample == .send || sample == .practice || sample == .begin else { return }
        _place = State(initialValue: VerseAddress(bookID: "RUT", chapter: 1, verse: 1))
    }
#endif

    static let ground = Color(hex: "0E151A")
    static let field = Color(hex: "25323A")

    var body: some View {
        GeometryReader { outer in
            ZStack(alignment: .top) {
                Self.ground.ignoresSafeArea()
                if !isJoining {
                    scene(safeTop: outer.safeAreaInsets.top, height: outer.size.height)
                        .ignoresSafeArea()
                }
                words(height: outer.size.height)
            }
        }
        .clock(overLight: lightUnderClock)
        // A tapped invite link is the strongest possible statement of
        // intent: it wins over whatever step was showing (S16).
        .onChange(of: model.pendingInvite, initial: true) { _, pending in
            if let pending { go(.join(pending.token)) }
        }
        .onChange(of: portraitItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self) { portrait = downsampledJPEG(data) }
            }
        }
        .sheet(isPresented: $choosingPlace) {
            PassageSheet { chosen in
                withAnimation(RibbonMotion.settle) { place = chosen }
                choosingPlace = false
            }
        }
    }

    /// The cards are photographs at dusk, and so is the door, where the
    /// build has its photograph.
    private var lightUnderClock: Bool {
        switch step {
        case .who, .join: false
        case .welcome: UIImage(named: "WelcomeBible.jpg") == nil
        default: true
        }
    }

    private var isJoining: Bool { if case .join = step { true } else { false } }

    private func go(_ next: Step) {
        typing = false
        withAnimation(reduceMotion ? RibbonMotion.arrive : RibbonMotion.cover) { step = next }
    }

    // MARK: - The scene

    /// How much of the screen the cloth has: most of it at the door, less
    /// where there is something to do, and none for the cards, which are
    /// pictures themselves.
    private func clothShare(_ step: Step) -> CGFloat {
        switch step {
        case .welcome: 0.54
        case .who: 0
        case .begin: 0.24
        case .invited, .signIn: 0.22
        case .practice: 0.2
        default: 0.34
        }
    }

    private func scene(safeTop: CGFloat, height: CGFloat) -> some View {
        let tall = clothShare(step) * height + (step == .who ? 0 : safeTop)
        let colour = place.map { BookCloth.color($0.bookID) } ?? Color(hex: "E8DBB9")
        return ZStack(alignment: .topLeading) {
            ClothShape()
                .fill(colour)
                .overlay {
                    if let photo = UIImage(named: "WelcomeBible.jpg"), step == .welcome {
                        Image(uiImage: photo).resizable().scaledToFill().clipShape(ClothShape())
                    }
                }
                .frame(height: max(0, tall))
                .frame(maxWidth: .infinity)
                .animation(RibbonMotion.settle, value: place)
            if step == .welcome {
                VStack(alignment: .leading, spacing: 0) {
                    WaveMark(color: BookCloth.ink)
                        .frame(width: 44, height: 44)
                }
                .padding(.leading, PageInk.margin)
                .padding(.top, safeTop + 16)
                .transition(quick)
                .accessibilityHidden(true)
            }
            HStack(alignment: .top, spacing: 14) {
                ForEach(Array(hanging.enumerated()), id: \.element.ink) { index, one in
                    PersonRibbon(
                        ink: one.ink, letter: one.letter, width: hanging.count > 3 ? 40 : 52,
                        length: max(0, tall * Self.falls[index % 7]),
                        delay: Double(index) * 0.09)
                }
            }
            .frame(maxWidth: .infinity)
            .opacity(step == .who ? 0 : 1)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }

    /// The ribbons in the book so far.
    private var hanging: [(ink: Ink, letter: String)] {
        let mine = (ink: ink, letter: name.first.map { String($0).uppercased() } ?? "")
        switch step {
        case .welcome: return [(.indigo, ""), (.rose, "")]
        case .invited, .signIn: return [(.indigo, "")]
        case .ribbon, .practice: return [mine]
        default:
            let free: [Ink] = Self.guests.filter { $0 != ink }
            let known: String = company == .one ? (theirs.first.map { String($0).uppercased() } ?? "") : ""
            var all = [mine]
            for index in 0..<(company ?? .one).others {
                all.append((ink: free[index], letter: index == 0 ? known : ""))
            }
            return all
        }
    }

    private static let falls: [CGFloat] = [0.74, 0.86, 0.62, 0.8, 0.68, 0.84, 0.7]
    static let guests: [Ink] = [.rose, .jade, .ochre, .indigo, .clay, .iris, .teal]

    private var quick: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(RibbonMotion.arrive.delay(0.2)),
            removal: .opacity.animation(.easeOut(duration: 0.12)))
    }

    /// Gone quickly; then the next comes up into its place.
    private var passage: AnyTransition {
        let arrives = AnyTransition.opacity.combined(with: reduceMotion ? AnyTransition.identity : AnyTransition.offset(x: 0, y: 24))
        return .asymmetric(
            insertion: arrives.animation(RibbonMotion.settle.delay(0.18)),
            removal: .opacity.animation(.easeOut(duration: 0.12)))
    }

    // MARK: - The words

    @ViewBuilder
    private func words(height: CGFloat) -> some View {
        let top = clothShare(step) * height
        ZStack(alignment: .top) {
            switch step {
            case .welcome: welcome.padding(.top, top + 16).transition(passage)
            case .invited: page(top) { invited }.transition(passage)
            case .signIn: page(top) { signIn }.transition(passage)
            case .ribbon: page(top) { ribbon }.transition(passage)
            case .who: who.transition(passage)
            case .them: page(top) { them }.transition(passage)
            case .begin: page(top) { begin }.transition(passage)
            case .send:
                page(top) { send }
                    .onAppear { if model.remote == nil || model.isSignedIn { mint() } }
                    .transition(passage)
            case .practice: page(top) { practice }.transition(passage)
            case .join(let token):
                JoinFlow(token: token, onDone: onDone, onStartInstead: {
                    // Declining the join forgets it, or the token would
                    // come back over the reading they start instead.
                    model.pendingInvite = nil
                    go(.ribbon)
                })
                .id(token)
                .transition(passage)
            }
        }
        .overlay(alignment: .topLeading) {
            if let back {
                Button(action: back) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(step == .who ? Palette.text : BookCloth.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(Copy.back)
                .padding(.leading, 10)
                .padding(.top, 6)
            }
        }
    }

    private var back: (() -> Void)? {
        switch step {
        case .invited, .signIn, .ribbon: return { go(.welcome) }
        case .who: return { go(.ribbon) }
        case .them: return { go(.who) }
        case .begin: return { go(company == .alone ? .who : .them) }
        default: return nil
        }
    }

    /// A step under the cloth: what it says scrolls if it must, and what it
    /// asks stays at the foot.
    private func page<Content: View>(_ top: CGFloat, _ content: () -> StepPage<Content>) -> some View {
        content().padding(.top, top + 8)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Copy.theApp)
                .font(RibbonType.displayMedium(40))
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Text(Copy.theAppDetail)
                .font(RibbonType.ui(18))
                .foregroundStyle(Palette.text.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            Spacer(minLength: 16)
            Bookplate(title: Copy.getStartedNow) { go(.ribbon) }
            OutlinePlate(title: Copy.iHaveAnInvite) { go(.invited) }
                .padding(.top, 12)
            if model.remote != nil {
                PlainPlate(title: Copy.iHaveAnAccount) { go(.signIn) }
            }
        }
        .foregroundStyle(Palette.text)
        .padding(.horizontal, PageInk.margin)
        .padding(.bottom, 8)
        .readableColumn()
    }

    private var invited: StepPage<some View> {
        StepPage(title: Copy.haveAnInvite, detail: Copy.openTheLink) {
            VStack(alignment: .leading, spacing: 12) {
                CentredTextField(
                    text: $pasted, prompt: Copy.pasteInvitePrompt, submitLabel: .go, keyboard: .URL,
                    centred: false, focus: $typing, onSubmit: accept)
                    .onChange(of: pasted) { _, text in
                        // Whole the moment it lands: no go button to find.
                        missed = false
                        if AppModel.inviteToken(fromPasted: text) != nil { accept() }
                    }
                if missed {
                    Text(Copy.thatLinkIsntAnInvite)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(Palette.text.opacity(0.8))
                }
            }
        }
    }

    private func accept() {
        guard let token = AppModel.inviteToken(fromPasted: pasted) else {
            missed = !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            return
        }
        go(.join(token))
    }

    private var signIn: StepPage<some View> {
        StepPage(title: Copy.iHaveAnAccount, detail: Copy.accountReason) {
            SignInInline(onSignedIn: {
                if model.me != nil { onDone() } else { go(.ribbon) }
            })
        }
    }

    private var ribbon: StepPage<some View> {
        StepPage(
            title: Copy.firstYourRibbon, detail: Copy.firstYourRibbonBody,
            button: Copy.next, ready: !trimmed(name).isEmpty && !committing, action: commitName
        ) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    NameField(name: $name, fill: Self.field, focused: $typing, onSubmit: { typing = false })
                    PhotosPicker(selection: $portraitItem, matching: .images) {
                        Group {
                            if let portrait, let image = UIImage(data: portrait) {
                                Image(uiImage: image).resizable().scaledToFill()
                            } else {
                                Image(systemName: "camera")
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(Palette.text)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(Self.field)
                            }
                        }
                        .frame(width: 60, height: 60)
                        .clipShape(Circle())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(Copy.addAFace)
                }
                InkGrid(chosen: ink) { ink = $0 }
            }
        }
    }

    private func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespaces) }

    private func commitName() {
        guard !trimmed(name).isEmpty, !committing else { return }
        committing = true
        Task {
            await model.completeOnboarding(name: trimmed(name), portraitData: portrait)
            committing = false
            // An account that came back with what it was reading has nothing
            // more to be asked.
            if let room = model.currentRoom, model.openReading(in: room) != nil {
                onDone()
                return
            }
            if let room = model.currentRoom { model.pickInk(ink, in: room) }
            go(.who)
        }
    }

    // MARK: Who

    private var who: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Copy.whoWith)
                .font(RibbonType.displayMedium(32))
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, PageInk.margin)
                .padding(.top, 56)
            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(Company.allCases, id: \.self) { one in
                        CompanyCard(company: one, mine: ink)
                            .containerRelativeFrame(.horizontal) { width, _ in min(width - 72, 420) }
                            .id(one)
                            .onTapGesture { withAnimation(RibbonMotion.handled) { company = one } }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(one.title). \(one.detail)")
                            .accessibilityAddTraits(company == one ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $company, anchor: .center)
            .contentMargins(.horizontal, 36, for: .scrollContent)
            .frame(maxHeight: .infinity)
            .padding(.vertical, 20)
            let chosen = company ?? .one
            VStack(alignment: .leading, spacing: 6) {
                Text(chosen.title)
                    .font(RibbonType.displayMedium(32))
                Text(chosen.detail)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(Palette.text.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 52, alignment: .top)
            }
            .id(chosen)
            .transition(quick)
            .animation(RibbonMotion.arrive, value: chosen)
            .padding(.horizontal, PageInk.margin)
            Bookplate(title: chosen.button) {
                // What the link will do follows from who it is for (A79).
                if let room = model.currentRoom { model.setDoor(chosen.door, of: room) }
                go(chosen == .alone ? .begin : .them)
            }
                .padding(.horizontal, PageInk.margin)
                .padding(.top, 16)
                .padding(.bottom, 8)
        }
        .foregroundStyle(Palette.text)
    }

    private var them: StepPage<some View> {
        let one = company == .one
        return StepPage(
            title: one ? Copy.andWho : Copy.nameTheGroup,
            detail: one ? Copy.andWhoBody : Copy.nameTheGroupBody,
            button: Copy.next, ready: !trimmed(theirs).isEmpty,
            action: {
                if company != .one, let room = model.currentRoom { model.renameRoom(room, to: theirs) }
                go(.begin)
            }
        ) {
            NameField(
                name: $theirs, prompt: one ? Copy.theirName : Copy.groupName,
                fill: Self.field, focused: $typing, onSubmit: { typing = false })
        }
    }

    // MARK: Where

    private var begin: StepPage<some View> {
        StepPage(
            title: Copy.whereToBegin, detail: nil,
            button: place.map { Copy.readPlace(whole($0)) } ?? Copy.next,
            ready: place != nil, action: commitPlace
        ) {
            VStack(alignment: .leading, spacing: 24) {
                Button { choosingPlace = true } label: {
                    HStack {
                        Text(place.map(whole) ?? Copy.anyPassage)
                            .font(place == nil ? RibbonType.ui(18) : RibbonType.displayMedium(22))
                            .foregroundStyle(place == nil ? Palette.text.opacity(0.7) : Palette.text)
                        Spacer(minLength: 8)
                        if place == nil {
                            Image(systemName: "magnifyingglass").foregroundStyle(Palette.text.opacity(0.7))
                        } else {
                            Text(Copy.change).font(RibbonType.ui(16)).foregroundStyle(Palette.text.opacity(0.7))
                        }
                    }
                    .padding(.horizontal, 18)
                    .frame(minHeight: 60)
                    .background(Self.field, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
                            .strokeBorder(Palette.chartreuse, lineWidth: 2)
                            .opacity(place == nil ? 0 : 1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                GoodPlaces(chosen: place.flatMap { $0.verse == 1 && $0.chapter == 1 ? $0.bookID : nil }) { id in
                    withAnimation(RibbonMotion.settle) { place = VerseAddress(bookID: id, chapter: 1, verse: 1) }
                }
                .padding(.horizontal, -PageInk.margin)
            }
        }
    }

    /// "Ruth", "Ruth 2", "Ruth 2:4": only as much as was chosen.
    private func whole(_ place: VerseAddress) -> String {
        if place.verse > 1 { return place.formatted }
        if place.chapter > 1 { return place.chapterFormatted }
        return Bible.book(id: place.bookID)?.name ?? place.formatted
    }

    private func commitPlace() {
        guard let place, let room = model.currentRoom else { return }
        let reading = model.reading(of: place.bookID, in: room)
        model.savePosition(reading: reading, address: place)
        go(company == .alone ? .practice : .send)
    }

    // MARK: The other ribbon

    private var send: StepPage<some View> {
        let who = company == .one && !trimmed(theirs).isEmpty ? firstName(trimmed(theirs)) : nil
        let book = place.flatMap { Bible.book(id: $0.bookID)?.name } ?? ""
        let message = Copy.inviteMessage(firstName(trimmed(name)), book)
        let needsAccount = model.remote != nil && !model.isSignedIn
        return StepPage(
            title: company == .one ? Copy.sendOther(who) : Copy.sendGroup,
            detail: needsAccount ? Copy.inviteNeedsSignIn : nil
        ) {
            VStack(alignment: .leading, spacing: 16) {
                if needsAccount {
                    SignInInline(onSignedIn: mint)
                } else {
                    // What they will get, as they will get it.
                    VStack(alignment: .leading, spacing: 6) {
                        Text(message).font(RibbonType.uiMedium(18))
                        Text("readribbon.app").font(RibbonType.ui(16)).opacity(0.75)
                    }
                    .foregroundStyle(BookCloth.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(ink.color, in: UnevenRoundedRectangle(
                        topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 4, topTrailingRadius: 20, style: .continuous))
                    Text(company == .one ? Copy.dontWait(who) : Copy.dontWait(nil))
                        .font(RibbonType.ui(18))
                        .foregroundStyle(Palette.text.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                    if let door = model.currentRoom?.door {
                        Text(Copy.whatTheLinkDoes(door, asks: door != .one, alone: true))
                            .font(RibbonType.ui(18))
                            .foregroundStyle(Palette.text.opacity(0.8))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if missedLink {
                        Text(Copy.linkNotReady)
                            .font(RibbonType.ui(18))
                            .foregroundStyle(Palette.text.opacity(0.8))
                            .fixedSize(horizontal: false, vertical: true)
                        OutlinePlate(title: Copy.tryAgain, action: mint)
                    }
                    if let invite, let room = model.currentRoom, model.linkIsReady(room) {
                        ShareLink(item: invite.url(), message: Text(message)) {
                            PlateWords(title: Copy.sendTheInvite)
                        }
                        .plated()
                        .simultaneousGesture(TapGesture().onEnded {
                            // The moment the link leaves the phone (A37).
                            model.inviteWasHandedOut(invite)
                            sentIt = true
                        })
                    }
                }
                PlainPlate(title: sentIt ? Copy.next : Copy.doThisLater) { go(.practice) }
            }
        }
    }

    @State private var sentIt = false
    /// The backend has not heard what the link should do (A79).
    @State private var missedLink = false

    private func mint() {
        guard let room = model.currentRoom else { return }
        let live = model.createInvite(for: room)
        invite = live
        missedLink = false
        Task {
            try? await model.pushInvite(live, for: room)
            missedLink = !model.linkIsReady(room)
        }
    }

    // MARK: One thing to try

    private var practice: StepPage<some View> {
        let at = place ?? VerseAddress(bookID: "RUT", chapter: 1, verse: 1)
        let text = model.scripture.verseText(at, translation: model.words(room: model.currentRoom)) ?? ""
        return StepPage(
            title: marked == nil ? (held ? Copy.tryColour : Copy.tryHold) : Copy.tryDone,
            detail: marked == nil ? nil : Copy.tryDoneBody,
            button: Copy.openMyBible, ready: true, action: onDone
        ) {
            VStack(alignment: .leading, spacing: 20) {
                Text("\(Text("\(at.verse) ").font(RibbonType.ui(16)))\(Text(text.trimmingCharacters(in: .whitespacesAndNewlines)))")
                    .font(RibbonType.scripture(24))
                    .lineSpacing(7)
                    .foregroundStyle(Palette.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        (marked?.color ?? Palette.text).opacity(marked != nil ? 0.34 : held ? 0.12 : 0),
                        in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
                    .scaleEffect(held && marked == nil && !reduceMotion ? 1.015 : 1, anchor: .leading)
                    .padding(.horizontal, -12)
                    .contentShape(Rectangle())
                    .onLongPressGesture(minimumDuration: 0.35) { lift() }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { lift() }
                if held {
                    InkGrid(chosen: marked) { chosen in
                        withAnimation(RibbonMotion.settle) { mark(chosen, at: at) }
                    }
                    .transition(.opacity)
                }
            }
        }
    }

    private func lift() {
        guard !held else { return }
        Haptics.shared.verseLifts()
        withAnimation(RibbonMotion.handled) { held = true }
    }

    /// A real mark, in their real book: "kept" is true.
    private func mark(_ chosen: Ink, at address: VerseAddress) {
        guard let room = model.currentRoom, let reading = model.openReading(in: room) else { return }
        if let old = model.highlights(in: reading, chapter: address.chapter)
            .first(where: { $0.authorID == model.me?.id && $0.range.startVerse == address.verse }) {
            model.removeHighlight(old)
        }
        _ = model.addHighlight(
            VerseRange(bookID: address.bookID, chapter: address.chapter, startVerse: address.verse, endVerse: address.verse),
            ink: chosen, in: reading)
        marked = chosen
    }
}

/// One step: what it says, what is on it, and what it asks.
struct StepPage<Content: View>: View {
    var title: String
    var detail: String?
    var button: String?
    var ready = true
    var action: () -> Void = {}
    @ViewBuilder var content: Content

    init(
        title: String, detail: String?, button: String? = nil, ready: Bool = true,
        action: @escaping () -> Void = {}, @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.detail = detail
        self.button = button
        self.ready = ready
        self.action = action
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(RibbonType.displayMedium(32))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let detail {
                    Text(detail)
                        .font(RibbonType.ui(18))
                        .foregroundStyle(Palette.text.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                }
                content.padding(.top, 24)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PageInk.margin)
            .padding(.vertical, 12)
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let button {
                Bookplate(title: button, ready: ready, action: action)
                    .padding(.horizontal, PageInk.margin)
                    .padding(.vertical, 8)
                    .readableColumn()
            }
        }
    }
}

/// One answer to who you read with, held up: a photograph of it where the
/// app has one, and the ribbons that would hang in the book.
private struct CompanyCard: View {
    var company: OnboardingFlow.Company
    var mine: Ink

    var body: some View {
        let inks = [mine] + OnboardingFlow.guests.filter { $0 != mine }.prefix(company.others)
        let photo = UIImage(named: company.photo + ".jpg")
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                } else {
                    Rectangle().fill(BookCloth.color(["RUT", "JON", "PHP", "MRK"][company.rawValue]))
                }
                HStack(alignment: .top, spacing: photo == nil ? 12 : 5) {
                    ForEach(Array(inks.enumerated()), id: \.element) { index, ink in
                        let share: CGFloat = [0.62, 0.74, 0.5, 0.68, 0.56, 0.72, 0.6][index]
                        LogoRibbon()
                            .fill(ink.color)
                            .frame(
                                width: photo == nil ? min(52, (proxy.size.width - 72) / CGFloat(inks.count) - 12) : 22,
                                height: photo == nil ? proxy.size.height * share : 60 + share * 50)
                    }
                }
                .padding(.leading, 28)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Anywhere in the Bible: type a place, or go by book and chapter.
struct PassageSheet: View {
    @Environment(AppModel.self) private var model
    var onChoose: (VerseAddress) -> Void

    @State private var query = ""
    @State private var hits: [ScriptureStore.SearchHit] = []
    @State private var book: BibleBook?

    var body: some View {
        let words = query.trimmingCharacters(in: .whitespaces)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SearchField(text: $query, prompt: Copy.searchBooks)
                    .padding(.top, 28)
                    .padding(.bottom, 12)
                if words.count >= 2 {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(hits.enumerated()), id: \.offset) { _, hit in
                            switch hit {
                            case .reference(let address):
                                row(address.formatted, nil) { onChoose(address) }
                            case .book(let id):
                                row(Bible.book(id: id)?.name ?? id, nil) {
                                    query = ""
                                    book = Bible.book(id: id)
                                }
                            case .verse(let address, let text):
                                row(address.formatted, text) { onChoose(address) }
                            }
                        }
                    }
                } else if let book {
                    HStack(spacing: 4) {
                        BackChevron { self.book = nil }.padding(.leading, -12)
                        Text(book.name)
                            .font(RibbonType.displayMedium(28))
                            .foregroundStyle(Palette.text)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 8)], spacing: 8) {
                        ForEach(1...book.chapterCount, id: \.self) { chapter in
                            Button { onChoose(VerseAddress(bookID: book.id, chapter: chapter, verse: 1)) } label: {
                                ChapterNumber(chapter: chapter, here: false, cloth: BookCloth.color(book.id))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                    .padding(.top, 12)
                } else {
                    ForEach(Bible.books) { one in
                        Button { book = one } label: {
                            PageRow(one.name) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(BookCloth.color(one.id))
                                    .frame(width: 28, height: 40)
                            }
                        }
                        .buttonStyle(.pressable)
                    }
                }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .room()
        .presentationBackground(Palette.ground)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task(id: words) {
            guard words.count >= 2 else { hits = []; return }
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            let found = await model.scripture.hits(matching: words, translation: model.me?.translation ?? .bsb)
            guard !Task.isCancelled else { return }
            hits = found
        }
    }

    private func row(_ title: String, _ detail: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) { PageRow(title, detail: detail) }.buttonStyle(.pressable)
    }
}

/// Portraits are small; keep them that way on disk.
func downsampledJPEG(_ data: Data, maxSide: CGFloat = 512) -> Data? {
    guard let image = UIImage(data: data) else { return nil }
    let scale = min(1, maxSide / max(image.size.width, image.size.height))
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let renderer = UIGraphicsImageRenderer(size: size)
    let resized = renderer.image { _ in
        image.draw(in: CGRect(origin: .zero, size: size))
    }
    return resized.jpegData(compressionQuality: 0.82)
}
