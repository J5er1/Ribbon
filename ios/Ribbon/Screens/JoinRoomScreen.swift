import SwiftUI
import PhotosUI
import RibbonCore

// S16 — accepting an invite. The screen shows a person, not a product:
// who is inviting, the room's name, one Join control. Account creation
// (§6.10 — no passwords) happens here when it has to, because joining is
// the first moment an account is genuinely needed — and it happens through
// `SignInInline`, the app's one sign-in thread, so a joiner's account is the
// same kind of account as everyone else's in the room.

struct JoinFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let token: UUID
    /// Joined; the room is current. The caller decides what "arriving"
    /// looks like.
    var onDone: () -> Void
    /// Onboarding only: the quiet way out to starting a room of your own.
    var onStartInstead: (() -> Void)?
    /// What the dead end's way out is called. Presented over the room it
    /// closes; pushed inside the menu it goes back one step instead — to the
    /// paste field, which is exactly where "ask for a new one" lands.
    var wayOut: String = Copy.close

    enum Phase: Equatable {
        case loading
        case preview
        case name
        /// The one sign-in thread (§6.10), whatever it is on this build —
        /// this screen does not get its own.
        case signIn
        case joining
        /// The link asks (A79), and they have been asked.
        case asked
        case dead(String)   // expired, full, unreachable — the line to show
    }

    @State private var phase: Phase = .loading
    @State private var preview: InvitePreview?
    @State private var name = ""
    @State private var portraitItem: PhotosPickerItem?
    @State private var portraitData: Data?
    /// Set down mid-join (the sheet swiped away): the join completes —
    /// they did join — but arriving must not happen underneath them.
    @State private var wasSetDown = false
    /// "Join as someone else": the person this phone already is, declined
    /// for this room. The name step then runs as it would for a stranger.
    @State private var asSomeoneElse = false
    /// The name is on its way to the model: one person per tap, however
    /// quick the second tap is.
    @State private var committing = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        GeometryReader { outer in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Whoever is asking, and the place beside them that is
                    // yours.
                    HStack(alignment: .top, spacing: 8) {
                        PersonRibbon(
                            ink: .rose, letter: preview?.inviterName?.prefix(1).uppercased() ?? "",
                            width: 76, length: outer.safeAreaInsets.top + 184)
                        PersonRibbon(
                            ink: .indigo, letter: asSomeoneElse || model.me == nil ? name.prefix(1).uppercased() : model.me?.monogram ?? "",
                            width: 76, length: outer.safeAreaInsets.top + 132, delay: 0.08)
                            .opacity(phase == .preview || phase == .loading ? 0.45 : 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .top)
                    .frame(height: outer.safeAreaInsets.top + 208, alignment: .top)
                    .cloth(PageInk.raised)
                    step
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, PageInk.margin)
                        .padding(.top, 28)
                        .padding(.bottom, 24)
                        .readableColumn()
                }
            }
            .ignoresSafeArea(edges: .top)
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        // Every step of the join gives way to the next by cross-fade —
        // including the dead end and "Joining", which used to cut in.
        .animation(RibbonMotion.settle, value: phase)
        .animation(RibbonMotion.arrive, value: preview?.inviterName)
        .room()
        .task { await loadPreview() }
        .onDisappear { wasSetDown = true }
    }

    // MARK: Steps

    @ViewBuilder
    private var step: some View {
        switch phase {
        case .loading:
            // A held beat, not a spinner. The preview answers fast or the
            // dead line takes its place.
            Color.clear.frame(height: 120)
        case .preview:
            previewStep
        case .name:
            nameStep
        case .signIn:
            signInStep
        case .joining:
            title(Copy.joining)
        case .asked:
            VStack(alignment: .leading, spacing: 0) {
                title(Copy.youveAsked)
                said(Copy.youveAskedBody(preview?.inviterName.flatMap { $0.isEmpty ? nil : firstName($0) }))
                    .padding(.top, 8)
                WayInButton(title: onStartInstead == nil ? Copy.done : Copy.readMeanwhile) {
                    settled()
                    onDone()
                }
                    .padding(.top, 28)
            }
        case .dead(let line):
            VStack(alignment: .leading, spacing: 24) {
                title(line)
                if let onStartInstead {
                    OutlinePlate(title: Copy.startARoomInstead, action: onStartInstead)
                } else {
                    // Presented over the room: a dead end still needs its
                    // own way out, not only the swipe.
                    OutlinePlate(title: wayOut) { dismiss() }
                }
            }
        }
    }

    private func title(_ words: String) -> some View {
        Text(words)
            .font(RibbonType.displayMedium(32))
            .foregroundStyle(Palette.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func said(_ words: String) -> some View {
        Text(words)
            .font(RibbonType.ui(18))
            .foregroundStyle(Palette.text.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var previewStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            title(preview?.member == true ? Copy.alreadyInIt : inviteLine)
            if let roomName = preview?.roomName, !roomName.isEmpty {
                said(roomName).padding(.top, 6)
            }
            if preview?.asks == true {
                said(Copy.theyLetYouIn).padding(.top, 8)
            }
            WayInButton(title: wayIn) { advanceFromPreview() }
                .padding(.top, 28)
            if let me = model.me, !asSomeoneElse, preview?.member != true {
                // Joining as the person this phone already is (A37): the
                // name is stated and can be declined, never re-asked.
                said(Copy.joiningAs(me.name)).padding(.top, 20)
                QuietControl(title: Copy.joinAsSomeoneElse) {
                    asSomeoneElse = true
                    name = ""
                    withAnimation(RibbonMotion.settle) { phase = .name }
                }
            }
            if let onStartInstead {
                QuietControl(title: Copy.startARoomInstead, action: onStartInstead)
            }
        }
    }

    private var wayIn: String {
        if preview?.member == true { return Copy.openIt }
        return preview?.asks == true ? Copy.askToJoin : Copy.join
    }

    private var inviteLine: String {
        if let inviter = preview?.inviterName, !inviter.isEmpty {
            return Copy.wantsToReadWithYou(firstName(inviter))
        }
        return Copy.someoneWantsToReadWithYou
    }

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            title(Copy.yourName)
            PhotosPicker(selection: $portraitItem, matching: .images) {
                ZStack {
                    if let portraitData, let image = UIImage(data: portraitData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 96, height: 96)
                            .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(PageInk.field)
                            .overlay(Circle().strokeBorder(Palette.rule, lineWidth: 1))
                            .frame(width: 96, height: 96)
                        Image(systemName: "camera").font(.system(size: 22)).foregroundStyle(PageInk.muted)
                    }
                }
                .animation(RibbonMotion.arrive, value: portraitData)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(Copy.addAFace)
            .onChange(of: portraitItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self) {
                        portraitData = downsampledJPEG(data)
                    }
                }
            }
            said(Copy.portraitReason)
            NameField(name: $name, focused: $nameFocused, onSubmit: advanceFromName)
            WayInButton(title: Copy.thatsMe, ready: !name.trimmingCharacters(in: .whitespaces).isEmpty) { advanceFromName() }
        }
        .onAppear { nameFocused = true }
    }

    /// Joining is the first moment an account is genuinely needed, so this
    /// is where it happens — and it is the same sign-in the rest of the app
    /// offers (Auth0 where the build has it, a passkey where the platform
    /// does, an emailed code underneath either). A second, hand-rolled
    /// email-and-code pair here would quietly mint a *different* kind of
    /// account from everyone else's, and the room would seat a stranger.
    private var signInStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            title(Copy.signIn)
            said(Copy.accountReason)
            SignInInline(onSignedIn: { join() })
            if let onStartInstead {
                // Never a step without a way out.
                QuietControl(title: Copy.startARoomInstead, action: onStartInstead)
            }
        }
    }

    // MARK: Movement

    private func loadPreview() async {
        guard let remote = model.remote else {
            phase = .dead(Copy.serverUnreachable)
            return
        }
        var attempts = 0
        while attempts < 3 {
            do {
                if let found = try await remote.invitePreview(token: token) {
                    preview = found
                    if found.expired {
                        phase = .dead(Copy.inviteExpired)
                    } else if found.full {
                        phase = .dead(Copy.roomFullForJoiner)
                    } else if found.asked == true {
                        // Asked before, and nobody has answered yet.
                        withAnimation(RibbonMotion.arrive) { phase = .asked }
                    } else {
                        withAnimation(RibbonMotion.arrive) { phase = .preview }
                    }
                    return
                }
            } catch {
                phase = .dead(Copy.serverUnreachable)
                return
            }
            attempts += 1
            if attempts < 3 {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
            }
        }
        phase = .dead(Copy.inviteNotFound)
    }

    private func advanceFromPreview() {
        withAnimation(RibbonMotion.settle) {
            if model.me == nil {
                phase = .name
            } else if !model.isSignedIn {
                phase = .signIn
            } else {
                phase = .joining
            }
        }
        if phase == .joining { join() }
    }

    private func advanceFromName() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !committing else { return }
        committing = true
        Task {
            defer { committing = false }
            if asSomeoneElse, model.me != nil {
                // A different person on the same phone: the name and face
                // change, the account underneath does not — an account is
                // one person, and joining somebody's room as their spouse
                // from their phone is the same person with another name.
                model.updateMe(name: trimmed)
                if let portraitData { await model.setPortrait(portraitData) }
            } else {
                await model.completeOnboarding(name: trimmed, portraitData: portraitData, startRoom: false)
            }
            withAnimation(RibbonMotion.settle) {
                phase = model.isSignedIn ? .joining : .signIn
            }
            if phase == .joining { join() }
        }
    }

    private func join() {
        phase = .joining
        Task {
            do {
                let roomID = try await model.joinRoom(inviteToken: token)
                // Only if it is still the one this flow is about: a second
                // link tapped while this join was in flight has already
                // replaced it, and clearing that would throw away an invite
                // nobody has answered yet.
                guard let roomID else {
                    // Still up: what it says next is what they came to hear.
                    withAnimation(RibbonMotion.settle) { phase = .asked }
                    return
                }
                settled()
                guard !wasSetDown else { return }
                model.switchRoom(to: roomID)
                onDone()
            } catch SupabaseError.notSignedIn {
                // A session this phone thought it had is gone (A37): the
                // sign-in step, not a dead end — the invite is still good.
                withAnimation(RibbonMotion.settle) { phase = .signIn }
            } catch SupabaseError.http(401, _) {
                withAnimation(RibbonMotion.settle) { phase = .signIn }
            } catch {
                phase = .dead(deadLine(for: error))
            }
        }
    }

    /// The invite is answered, and is not offered again. Presented over
    /// the room, this is also what puts the sheet away, so an ask says it
    /// only once it has been read.
    private func settled() {
        if model.pendingInvite?.token == token { model.pendingInvite = nil }
    }

    /// The database names what happened; the screen says it plainly.
    private func deadLine(for error: Error) -> String {
        if case SupabaseError.http(_, let body) = error {
            if body.contains("room_full") { return Copy.roomFullForJoiner }
            if body.contains("invite_expired") { return Copy.inviteExpired }
            if body.contains("invite_not_found") { return Copy.inviteNotFound }
        }
        return Copy.serverUnreachable
    }
}
