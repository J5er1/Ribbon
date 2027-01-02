import SwiftUI
import PhotosUI
import RibbonCore

// S14 + S18 — the menu, as two screens (ledger A29).
//
// The room's name, top-left, opens *the room*: who is in it, what it tells
// you, and the rooms you are in. Your face, top-right, opens *You*: how you
// read, what this phone holds, and your account. Two questions, two doors,
// two screens — where one long menu used to answer both by scrolling.
//
// Both are pages, not sheets: a pinned bar with only the way out, a display
// title on the page, a lede under it, and tiles. No icons anywhere. Every
// row is paper; every group is a stack of paper with seams; everything that
// undoes is a quiet control at the foot.

/// Where the menu opens. The room's name and your own portrait are two
/// different questions, and they arrive at two different screens.
enum MenuEntry: String, Identifiable {
    /// The room's name, top-left: the room, and your rooms.
    case rooms
    /// Your portrait, top-right: You.
    case you

    var id: String { rawValue }
}

/// The screens the menu pushes. The four settings screens are S19–S22;
/// the join is the door for a link this phone could not tap.
private enum MenuRoute: Hashable {
    case text
    case notifications
    case downloads
    case plan
    /// What's new, read again (A65): every release, newest first.
    case whatsNew
    case joinWithInvite
    case join(UUID)
    /// This group, from Settings (I48).
    case room
}

/// A room whose invite is being handed out.
private struct InviteTarget: Identifiable {
    let room: Room
    var id: UUID { room.id }
}

struct MenuScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let entry: MenuEntry
    /// Switching rooms; the room being left may have a book open over it.
    var onSwitch: (UUID) -> Void

    @State private var path = NavigationPath()
    @State private var showNewRoom = false
    @State private var inviting: InviteTarget?
    @State private var closeAfterInviting = false
    /// A room just made, waiting for the naming sheet to finish going away
    /// before its invite is handed out.
    @State private var stagedRoom: Room?
    /// A room's shelf, written to a file and being handed on (A73).
    @State private var keeping: KeptShelf?
    /// What the menu's pushed pages grow out of (I45): an ember on You.
    @Namespace private var flowSpace

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch entry {
                case .rooms:
                    roomPage { dismiss() }
                case .you:
                    SettingsScreen(
                        onClose: { dismiss() },
                        onText: { path.append(MenuRoute.text) },
                        onRoom: { path.append(MenuRoute.room) },
                        onDownloads: { path.append(MenuRoute.downloads) },
                        onNotifications: { path.append(MenuRoute.notifications) },
                        onWhatsNew: { path.append(MenuRoute.whatsNew) },
                        onBeingFound: { path.append(FindRoute.beingFound) })
                }
            }
            .background(EdgeSwipeBack())
            .navigationDestination(for: MenuRoute.self) { route in
                destination(route)
            }
            .navigationDestination(for: FindRoute.self) { route in
                finding(route)
            }
            .navigationDestination(for: PersonRoute.self) { route in
                // An ember's record names who read it, as portraits, and a
                // portrait goes to its person (S12) — here too, now that a
                // record can be opened from your shelf (A67). Without this
                // the faces in it would be links that go nowhere.
                if let personRoom = model.room(route.roomID) {
                    PersonScreen(
                        personID: route.personID,
                        room: personRoom,
                        onOpenVerse: { verse, readingID in
                            model.pendingDestination = .verse(roomID: personRoom.id, readingID: readingID, verse: verse)
                        })
                }
            }
        }
        .environment(\.flowSpace, flowSpace)
        .sheet(isPresented: $showNewRoom, onDismiss: {
            // Naming and inviting are two steps that should feel like one
            // (S15) — the invite follows the naming, both over the menu, and
            // the menu closes behind them. After it, though, not during:
            // presenting the second sheet while the first is still going
            // drops it. So the room is staged, and the invite opens on the
            // naming sheet's own dismissal.
            guard let room = stagedRoom else { return }
            stagedRoom = nil
            closeAfterInviting = true
            inviting = InviteTarget(room: room)
        }) {
            NewRoomSheet { room in stagedRoom = room }
        }
        // The shelf, handed on: the moment a room closes on this phone, and
        // whenever a closed room's shelf is asked for again (A73). With no
        // room left open, the menu has nothing under it and goes too.
        .sheet(item: $keeping, onDismiss: {
            if model.currentRoom == nil { dismiss() }
        }) { kept in
            ActivitySheet(items: [kept.url])
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $inviting, onDismiss: {
            if closeAfterInviting {
                closeAfterInviting = false
                dismiss()
            }
        }) { target in
            InviteSheet(room: target.room)
        }
    }

    /// The room, at the root or pushed from Settings; `onClose` is the way
    /// back from whichever it is.
    @ViewBuilder
    private func roomPage(onClose: @escaping () -> Void) -> some View {
        if let room = model.currentRoom {
            RoomMenuScreen(
                room: room,
                onClose: onClose,
                onInvite: { closeAfterInviting = false; inviting = InviteTarget(room: room) },
                onNotifications: { path.append(MenuRoute.notifications) },
                onPlan: { path.append(MenuRoute.plan) },
                onStartARoom: { showNewRoom = true },
                onJoinWithInvite: { path.append(MenuRoute.joinWithInvite) },
                onFindARoom: { path.append(FindRoute.find) },
                onPerson: { face in path.append(FindRoute.person(face)) },
                onKeep: { closed in keep(closed) })
        } else {
            GrainBackground()
        }
    }

    private func keep(_ room: Room) {
        if let url = model.shelfFile(for: room) { keeping = KeptShelf(url: url) }
    }

    /// Being found (A72): finding, a found room, a found person, and your
    /// own being found, each a page inside the menu.
    @ViewBuilder
    private func finding(_ route: FindRoute) -> some View {
        switch route {
        case .find:
            FindRoomScreen(
                onRoom: { room in path.append(FindRoute.room(room.id)) },
                onPerson: { face in path.append(FindRoute.person(face)) },
                onBeingFound: { path.append(FindRoute.beingFound) })
        case .room(let id):
            FoundRoomScreen(
                roomID: id,
                onPerson: { face in path.append(FindRoute.person(face)) },
                onBeingFound: { path.append(FindRoute.beingFound) })
            .id(id)
        case .person(let face):
            FoundPersonScreen(face: face, onRoom: { room in path.append(FindRoute.room(room.id)) })
                .id(face.id)
        case .beingFound:
            BeingFoundScreen()
        }
    }

    @ViewBuilder
    private func destination(_ route: MenuRoute) -> some View {
        switch route {
        case .room:
            roomPage { if !path.isEmpty { path.removeLast() } }
        case .text:
            TextSettingsScreen()
        case .notifications:
            NotificationSettingsScreen()
        case .downloads:
            DownloadsScreen()
        case .plan:
            PlanScreen()
        case .whatsNew:
            // The launch's screen with every release on it (A65), pushed
            // here rather than drawn over the room. Leaving goes back to
            // You and records nothing: whether a launch shows the screen is
            // the model's decision, and reading it again never touches it.
            WhatsNewScreen(history: WhatsNew.releases) {
                if !path.isEmpty { path.removeLast() }
            }
            .toolbar(.hidden, for: .navigationBar)
        case .joinWithInvite:
            JoinWithInviteScreen { token in
                path.append(MenuRoute.join(token))
            }
        case .join(let token):
            // The same S16 thread a tapped link runs, pushed rather than
            // presented — so the join is inside the menu it was started from.
            JoinFlow(
                token: token,
                onDone: { dismiss() },
                // A dead invite here goes back to the field rather than out
                // of the menu — "ask for a new one" and paste the new one.
                wayOut: Copy.back)
            .id(token)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

// MARK: - The room (S14/S15/S19/S22)

private struct RoomMenuScreen: View {
    @Environment(AppModel.self) private var model
    let room: Room
    var onClose: () -> Void
    var onInvite: () -> Void
    var onNotifications: () -> Void
    var onPlan: () -> Void
    var onStartARoom: () -> Void
    var onJoinWithInvite: () -> Void
    var onFindARoom: () -> Void
    var onPerson: (PublicFace) -> Void
    /// A room's shelf to hand on: one that has just closed, or an older one.
    var onKeep: (Room) -> Void

    @State private var showInkPicker = false

    /// The group, as a page of its own (I48): everyone's ribbon hanging from
    /// the top of the screen on a plain cloth, each one a person to go to;
    /// its name; what it asks of you; how it is set; and the ways out.
    var body: some View {
        let alone = model.members(of: room).count < 2
        let canInvite = model.remote != nil && !model.isFull(room) && model.mayLetIn(room)
        GeometryReader { outer in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HungRibbons(room: room, hungFrom: outer.safeAreaInsets.top)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(model.spokenName(of: room))
                            .font(RibbonType.displayMedium(40))
                            .foregroundStyle(Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        if let book = model.openReading(in: room).flatMap({ Bible.book(id: $0.bookID)?.name }) {
                            Text(Copy.readingNow(book))
                                .font(RibbonType.ui(18))
                                .foregroundStyle(PageInk.muted)
                                .padding(.top, 4)
                        }

                        // Asks into this room (A72), first: somebody is
                        // waiting at the door.
                        ForEach(model.knocks(on: room)) { knock in
                            KnockTile(knock: knock, onPerson: onPerson)
                                .padding(.top, 20)
                                .transition(.opacity)
                        }

                        if canInvite && alone {
                            Bookplate(title: Copy.inviteSomeone, action: onInvite).padding(.top, 24)
                        }

                        VStack(alignment: .leading, spacing: 0) {
                            if canInvite && !alone {
                                line(Copy.inviteSomeone, action: onInvite)
                            } else if model.isFull(room) {
                                // S15's full state, said where the invite was.
                                PageRow(Copy.roomHoldsTwelve, leads: false)
                            } else if model.remote != nil, !model.mayLetIn(room) {
                                // A youth group's door is its leader's (A79).
                                PageRow(
                                    Copy.letsPeopleIn(room.leaderID.flatMap { model.person($0) }.map { firstName($0.name) }),
                                    leads: false)
                            }
                            // Ink is who you are from three people up (§4.5).
                            if model.inkIsIdentity(in: room), let ink = model.myMembership(in: room)?.ink {
                                line(Copy.yourColourIn, detail: ink.displayName) { showInkPicker = true }
                            }
                            line(Copy.whatYoureTold, detail: Copy.whatYoureToldDetail, action: onNotifications)
                            RoomLines(room: room)
                            line(Copy.whatItCosts, action: onPlan)
                        }
                        .padding(.top, 20)

                        RoomWaysOut(room: room, onLeft: onClose, onClosed: onKeep)
                            .padding(.top, 28)

                        // More groups than this one.
                        SectionLabel(Copy.moreGroups).padding(.top, 48)
                        VStack(alignment: .leading, spacing: 0) {
                            line(Copy.readWithSomeoneElse, detail: Copy.readWithSomeoneElseDetail, action: onStartARoom)
                            // A join goes through the backend and cannot
                            // happen without one (§6.1).
                            if model.remote != nil { line(Copy.iHaveAnInvite, action: onJoinWithInvite) }
                            // Finding needs an account to ask with (A72).
                            if model.discoveryAvailable { line(Copy.findARoom, action: onFindARoom) }
                        }
                        .padding(.top, 4)

                        ClosedRoomsSection(onKeep: onKeep)
                            .padding(.top, 36)
                    }
                    .padding(.horizontal, PageInk.margin)
                    .padding(.top, 28)
                    .padding(.bottom, 24)
                    .readableColumn()
                }
                .animation(RibbonMotion.arrive, value: model.knocks(on: room).map(\.id))
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .wayBack(onClose, label: Copy.close)
        }
        .room()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showInkPicker) {
            InkPickerSheet(room: room)
        }
    }

    private func line(_ title: String, detail: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) { PageRow(title, detail: detail) }.buttonStyle(.pressable)
    }
}

/// Everyone in the group, as their ribbons (I48), hanging from above the
/// clock onto a plain cloth: two broad ones, or as many as twelve narrow.
/// A ribbon goes to its person.
private struct HungRibbons: View {
    @Environment(AppModel.self) private var model
    let room: Room
    var hungFrom: CGFloat

    /// No two neighbours the same length.
    private static let lengths: [CGFloat] = [132, 184, 112, 160, 124, 176, 118, 150]

    var body: some View {
        let members = model.members(of: room)
        let width: CGFloat = switch members.count {
        case ...2: 76
        case 3...4: 56
        case 5...6: 42
        default: 24
        }
        HStack(alignment: .top, spacing: members.count > 6 ? 3 : 8) {
            ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                let person = model.person(member.personID)
                NavigationLink(value: PersonRoute(personID: member.personID, roomID: room.id)) {
                    PersonRibbon(
                        ink: model.ribbonInk(of: member.personID, in: room),
                        letter: person?.monogram ?? "", width: width,
                        length: hungFrom + Self.lengths[index % Self.lengths.count],
                        delay: Double(index) * 0.06)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(person?.name ?? Copy.someone)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .frame(height: hungFrom + 208, alignment: .top)
        .cloth(PageInk.raised)
    }
}

/// The group's own lines: its name, and being found.
private struct RoomLines: View {
    @Environment(AppModel.self) private var model
    let room: Room
    private enum Field { case name, about }
    @State private var editing: Field?
    @State private var name = ""
    @State private var about = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if editing == .name {
                field($name, prompt: Copy.roomName)
            } else {
                row(Copy.nameThisRoom, detail: room.name) {
                    name = room.name ?? ""
                    edit(.name)
                }
            }
            // Being found (A72): your yes, and the room's line for the
            // people who find it. Who has not said yes is never named.
            // A youth group is never found: it is its leader's to fill (A79).
            if model.discoveryAvailable, room.door != .leader {
                SettingSwitch(Copy.letThisRoomBeFound, subtitle: opennessLine, isOn: Binding(
                    get: { model.myMembership(in: room)?.wouldOpen ?? false },
                    set: { model.setWouldOpen($0, in: room) }))
                if editing == .about {
                    field($about, prompt: Copy.roomLinePrompt)
                } else {
                    row(Copy.aLineAboutThisRoom, detail: room.line) {
                        about = room.line ?? ""
                        edit(.about)
                    }
                }
            }
        }
        .animation(RibbonMotion.settle, value: editing)
        .onChange(of: focused) { _, now in if !now { commit() } }
    }

    private func row(_ title: String, detail: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) { PageRow(title, detail: detail) }
            .buttonStyle(.pressable)
            .transition(.opacity)
    }

    private func field(_ text: Binding<String>, prompt: String) -> some View {
        NameField(name: text, prompt: prompt, focused: $focused, onSubmit: commit)
            .padding(.vertical, 12)
            .onAppear { focused = true }
            .transition(.opacity)
    }

    /// Open a field, having put away the one before it: its caret leaving
    /// must not close this one.
    private func edit(_ field: Field) {
        commit()
        focused = false
        DispatchQueue.main.async { editing = field }
    }

    private func commit() {
        switch editing {
        case .name: model.renameRoom(room, to: name)
        case .about: model.setLine(about, of: room)
        case nil: return
        }
        editing = nil
    }

    private var opennessLine: String {
        switch model.openness(of: room) {
        case .closed: return Copy.roomOpensWhenEveryone
        case .waitingForOthers: return Copy.youSaidYesWaiting
        case .open: return Copy.roomIsOpen
        }
    }
}

/// The ways out, in the warning ink and never hidden: leaving, and closing
/// it for everyone (§6.8, A73). Each is asked about once.
private struct RoomWaysOut: View {
    @Environment(AppModel.self) private var model
    let room: Room
    var onLeft: () -> Void
    /// The room closed on this request (A73): its shelf is handed on.
    var onClosed: (Room) -> Void

    private enum Leaving { case confirm, notes }
    @State private var leaving: Leaving?
    @State private var closingQuestion: ConfirmState?
    @State private var closingLine: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            out(Copy.leaveThisRoom) { leaving = .confirm }
            if model.closingAvailable {
                HairlineRule()
                closing.confirm($closingQuestion, dismissTitle: Copy.neverMind)
            }
        }
        .confirm(leaveDialog)
    }

    private func out(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(RibbonType.uiMedium(18))
                .foregroundStyle(Color(hex: "F08D80"))
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }

    @ViewBuilder
    private var closing: some View {
        VStack(alignment: .leading, spacing: 0) {
            // A yes that is waiting is offered again once saying it closes
            // the room: it went quiet, or the last one said yes or left.
            if model.closing(of: room) == .waitingForOthers && !model.closesOnYourYes(room) {
                said(Copy.youAskedToClose).padding(.top, 16)
                QuietControl(title: Copy.takeItBack) { takeBackClosing() }
            } else {
                out(Copy.closeThisRoom) {
                    closingQuestion = ConfirmState(
                        question: model.closeQuestion(for: room),
                        choices: [ConfirmChoice(Copy.closeThisRoom, destructive: true) { askToClose() }])
                }
            }
            if let closingLine { said(closingLine).transition(.opacity) }
        }
        .animation(RibbonMotion.arrive, value: model.closing(of: room))
    }

    private func said(_ words: String) -> some View {
        Text(words)
            .font(RibbonType.ui(16))
            .foregroundStyle(PageInk.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func askToClose() {
        closingQuestion = nil
        closingLine = nil
        let asked = room
        Task {
            do {
                if try await model.askToClose(asked) { onClosed(asked) }
            } catch {
                closingLine = Copy.serverUnreachable
            }
        }
    }

    private func takeBackClosing() {
        closingLine = nil
        Task {
            do {
                try await model.takeBackClosing(room)
            } catch {
                closingLine = Copy.serverUnreachable
            }
        }
    }

    private var leaveDialog: Binding<ConfirmState?> {
        Binding(
            get: {
                switch leaving {
                case nil: return nil
                case .confirm:
                    return ConfirmState(question: Copy.leaveRoomConfirm, choices: [
                        ConfirmChoice(Copy.leaveThisRoom, destructive: true) { leaving = .notes },
                    ])
                case .notes:
                    return ConfirmState(question: Copy.leaveNotesQuestion, choices: [
                        ConfirmChoice(Copy.leaveThem) { leave(keepNotes: true) },
                        ConfirmChoice(Copy.takeThemBack, destructive: true) { leave(keepNotes: false) },
                    ])
                }
            },
            set: { if $0 == nil { leaving = nil } })
    }

    private func leave(keepNotes: Bool) {
        leaving = nil
        model.leaveRoom(room, keepNotesBehind: keepNotes)
        onLeft()
    }
}

/// The account (§6.10): an emailed code, no passwords. Signed out is a
/// state, not a nag — one quiet line, and the reason stated plainly. Absent
/// entirely in a build with no backend (§6.1: no dead controls).
struct AccountSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Where a question is asked: over the whole screen, so the screen's.
    @Binding var asking: ConfirmState?
    /// The account has gone, and the person with it (A83).
    var onSignedOut: () -> Void = {}

    @State private var signingIn = false
    @State private var signingOut = false
    @State private var passkeyLine: String?

    var body: some View {
        if model.remote != nil {
            Group {
                if model.isSignedIn {
                    SettingsGroup(
                        title: Copy.yourAccount,
                        footnote: model.canAddAPasskey ? (passkeyLine ?? Copy.passkeyReason) : nil,
                        footnoteAnnounces: true
                    ) {
                        if let address = model.accountEmail {
                            SettingValue(address, note: Copy.accountReason)
                        }
                        // §6.10 wants a passkey where there is one. Offered
                        // here, on the account, because that is what it
                        // belongs to — and only ever added to the emailed
                        // code, never in place of it.
                        if model.canAddAPasskey {
                            SettingRow(Copy.addAPasskey, chevron: false) { addPasskey() }
                        }
                        SettingRow(signingOut ? Copy.signingOut : Copy.signOut, chevron: false) { signOut() }
                            .disabled(signingOut)
                    }
                } else if signingIn {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(Copy.yourAccount)
                            .padding(.horizontal, RibbonShape.textInset)
                        SignInInline(
                            onSignedIn: { signingIn = false },
                            onCancel: { signingIn = false })
                        .padding(.horizontal, RibbonShape.textInset)
                        .padding(.vertical, 18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .tile()
                    }
                } else {
                    SettingsGroup(title: Copy.yourAccount, footnote: Copy.accountReason) {
                        SettingRow(Copy.signIn, chevron: false) { signingIn = true }
                    }
                }
            }
            .animation(RibbonMotion.arrive(still: reduceMotion), value: model.isSignedIn)
            .animation(RibbonMotion.arrive(still: reduceMotion), value: signingIn)
        }
    }

    private func signOut(leavingUnsent: Bool = false) {
        guard !signingOut else { return }
        signingIn = false
        signingOut = true
        Task {
            defer { signingOut = false }
            if await model.signOut(leavingUnsent: leavingUnsent) {
                onSignedOut()
            } else {
                asking = ConfirmState(question: Copy.signOutUnsentQuestion, choices: [
                    ConfirmChoice(Copy.signOutAnyway, destructive: true) { signOut(leavingUnsent: true) },
                ])
            }
        }
    }

    private func addPasskey() {
        passkeyLine = nil
        Task {
            do {
                try await model.registerPasskey()
                passkeyLine = Copy.passkeyAdded
            } catch Passkeys.Failure.cancelled {
                // Dismissed the sheet. Nothing happened, and nothing is said.
            } catch {
                passkeyLine = Copy.passkeyWasntAdded
            }
        }
    }
}

// MARK: - Joining a second room (S16, from the menu)

/// The door for a link this phone could not tap: one that arrived in an
/// email on a laptop, or in a thread this phone can't open. It takes the
/// link or the code out of it and hands the token to the same join thread.
struct JoinWithInviteScreen: View {
    @Environment(\.dismiss) private var dismiss
    var onToken: (UUID) -> Void

    @State private var pasted = ""
    @State private var missed = false

    var body: some View {
        RibbonScreen(title: Copy.joinWithAnInvite, lede: Copy.theLinkBringsYouIn, onBack: { dismiss() }) {
            VStack(alignment: .leading, spacing: 14) {
                CentredTextField(
                    text: $pasted, prompt: Copy.pasteInvitePrompt,
                    submitLabel: .go, onSubmit: accept)
                .onChange(of: pasted) { _, text in
                    // A pasted link is complete the moment it lands — don't
                    // make them find a go button.
                    missed = false
                    if AppModel.inviteToken(fromPasted: text) != nil { accept() }
                }
                if missed {
                    Text(Copy.thatLinkIsntAnInvite)
                        .font(RibbonType.ui(14))
                        .foregroundStyle(Palette.muted)
                        .padding(.horizontal, RibbonShape.textInset)
                        .transition(.opacity)
                }
            }
            .animation(RibbonMotion.arrive, value: missed)
        }
    }

    private func accept() {
        guard let token = AppModel.inviteToken(fromPasted: pasted) else {
            if !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                missed = true
            }
            return
        }
        onToken(token)
    }
}

/// The one text field the product has: paper, a hairline edge, the prompt
/// in the muted colour, the text in ivory. Used for a name, a room's name,
/// an email, a code, a pasted link.
struct CentredTextField: View {
    @Binding var text: String
    var prompt: String
    var submitLabel: SubmitLabel = .done
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var centred = true
    /// The caller's hold on the caret, when it wants one — to raise the
    /// keyboard as a step arrives, or to put it away. The field keeps its
    /// own otherwise. Passed in rather than laid over the field from
    /// outside, so that one binding, not two, decides where focus is.
    var focus: FocusState<Bool>.Binding?
    var onSubmit: () -> Void = {}

    @FocusState private var ownFocus: Bool

    var body: some View {
        let focused = focus?.wrappedValue ?? ownFocus
        TextField("", text: $text, prompt: Text(prompt).foregroundStyle(PageInk.muted))
            .font(RibbonType.ui(18))
            .foregroundStyle(Palette.text)
            .multilineTextAlignment(centred ? .center : .leading)
            .keyboardType(keyboard)
            .textContentType(contentType)
            .textInputAutocapitalization(keyboard == .emailAddress || keyboard == .numberPad || keyboard == .URL ? .never : .words)
            .autocorrectionDisabled(keyboard != .default)
            .submitLabel(submitLabel)
            .onSubmit(onSubmit)
            .focused(focus ?? $ownFocus)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            // The field you are typing into says so (A53).
            .overlay {
                RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
                    .strokeBorder(Palette.chartreuse.opacity(focused ? 0.8 : 0), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
            .animation(RibbonMotion.arrive, value: focused)
            .accessibilityLabel(prompt)
    }
}
