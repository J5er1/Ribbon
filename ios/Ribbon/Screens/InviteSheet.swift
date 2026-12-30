import SwiftUI
import RibbonCore

// S15 — making a group, and inviting. The link is the whole mechanism: no
// contact-list permission, no email field, no invite-by-username.

/// The invite (I48): your ribbon and an empty place beside it, the message
/// as it will arrive, and the one thing to do with it.
struct InviteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room

    @State private var invite: Invite?
    @State private var sent = false

    var body: some View {
        let needsAccount = model.remote != nil && !model.isSignedIn
        let ink = model.me.map { model.ribbonInk(of: $0.id, in: room) } ?? .indigo
        let book = model.openReading(in: room).flatMap { Bible.book(id: $0.bookID)?.name }
        let message = Copy.inviteMessage(firstName(model.me?.name ?? ""), book ?? Copy.theBibleItself)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(model.isFull(room) ? Copy.groupIsFull : Copy.inviteSomeone)
                    .font(RibbonType.displayMedium(32))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if model.isFull(room) {
                    said(Copy.roomHoldsTwelve)
                } else if needsAccount {
                    // The account happens here, at the moment it is needed,
                    // never as a wall at launch (§6.1, §6.10).
                    said(Copy.inviteNeedsSignIn)
                    SignInInline(onSignedIn: { mint() })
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
                    said(Copy.dontWait(nil))
                    if let invite {
                        ShareLink(item: invite.url(), message: Text(message)) {
                            PlateWords(title: Copy.sendTheInvite)
                        }
                        .plated()
                        // Opening the share sheet is the moment the link
                        // leaves the phone (A37): from here on the room may
                        // say the invite is out.
                        .simultaneousGesture(TapGesture().onEnded {
                            model.inviteWasHandedOut(invite)
                            sent = true
                        })
                    }
                }
                PlainPlate(title: sent || model.isFull(room) ? Copy.done : Copy.doThisLater) { dismiss() }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.top, 36)
            .padding(.bottom, 12)
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .presentationBackground(PageInk.raised)
        .presentationDetents([.fraction(0.72), .large])
        .presentationCornerRadius(RibbonShape.group)
        .task(id: room.id) { if !model.isFull(room) { mint() } }
    }

    private func said(_ words: String) -> some View {
        Text(words)
            .font(RibbonType.ui(18))
            .foregroundStyle(Palette.text.opacity(0.8))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Minting again reuses the live invite, and registers it once the
    /// backend knows who is asking.
    private func mint() {
        let live = model.createInvite(for: room)
        invite = live
        Task { try? await model.pushInvite(live, for: room) }
    }
}

/// S15's naming half: a group besides the one you are in.
struct NewRoomSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var onCreated: (Room) -> Void

    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.nameYourGroup)
                    .font(RibbonType.displayMedium(32))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(Copy.nameYourGroupDetail)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(Palette.text.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                NameField(name: $name, prompt: Copy.groupName, focused: $focused, onSubmit: make)
                    .padding(.top, 20)
                Bookplate(title: Copy.startARoomControl, action: make).padding(.top, 20)
                PlainPlate(title: Copy.neverMind) { dismiss() }.padding(.top, 4)
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.top, 36)
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .presentationBackground(PageInk.raised)
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(RibbonShape.group)
    }

    private func make() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let room = model.createRoom(named: trimmed.isEmpty ? nil : trimmed)
        dismiss()
        onCreated(room)
    }
}
