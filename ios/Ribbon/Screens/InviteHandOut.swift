import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import RibbonCore

/// The link, and the two ways it leaves the phone (A84): sent, or scanned
/// off this screen by somebody beside you. The invite sheet and the way in
/// both show this, and it makes its own link as it appears, so neither can
/// be on screen with nothing to hand over.
struct InviteHandOut: View {
    @Environment(AppModel.self) private var model
    let room: Room
    let message: String
    @Binding var sent: Bool

    @State private var invite: Invite?
    /// The link could not be made ready: the backend has not heard what it
    /// should do (A79).
    @State private var missed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let live, model.linkIsReady(room) {
                ShareLink(item: live.url(), message: Text(message)) {
                    PlateWords(title: Copy.sendTheInvite)
                }
                .plated()
                // Opening the share sheet is the moment the link leaves the
                // phone (A37): from here on the room may say the invite is
                // out.
                .simultaneousGesture(TapGesture().onEnded {
                    model.inviteWasHandedOut(live)
                    sent = true
                })
                HStack(spacing: 16) {
                    InviteCode(link: live.url())
                        .frame(width: 148, height: 148)
                    Text(Copy.scanTheInvite)
                        .font(RibbonType.ui(18))
                        .foregroundStyle(Palette.text.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if missed {
                Text(Copy.linkNotReady)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(Palette.text.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                OutlinePlate(title: Copy.tryAgain) { Task { await mint() } }
            }
        }
        .task(id: room.id) { await mint() }
    }

    /// The link that works now. One that was ended while this was on screen
    /// must not stay here to be scanned.
    private var live: Invite? {
        guard let invite else { return nil }
        let now = Date()
        return model.state.invites.first { $0.id == invite.id && $0.expiresAt > now }
            ?? model.state.invites.last { $0.roomID == room.id && $0.expiresAt > now }
    }

    /// Minting again reuses the live invite, and registers it once the
    /// backend knows who is asking.
    private func mint() async {
        let made = model.createInvite(for: room)
        invite = made
        missed = false
        try? await model.pushInvite(made, for: room)
        missed = !model.linkIsReady(room)
    }
}

/// A link as a square for a camera. Dark on light whatever the page is, with
/// the clear edge round it that a camera needs to find it.
struct InviteCode: View {
    let link: URL
    @State private var image: CGImage?

    var body: some View {
        RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
            .fill(Color(hex: "F3F0E6"))
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding(12)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(Copy.inviteCodeLabel)
            .accessibilityAddTraits(.isImage)
            .task(id: link) { image = Self.draw(link) }
    }

    private static func draw(_ link: URL) -> CGImage? {
        let code = CIFilter.qrCodeGenerator()
        code.message = Data(link.absoluteString.utf8)
        code.correctionLevel = "M"
        let inked = CIFilter.falseColor()
        inked.inputImage = code.outputImage
        inked.color0 = CIColor(red: 20 / 255, green: 18 / 255, blue: 13 / 255)
        inked.color1 = CIColor(red: 243 / 255, green: 240 / 255, blue: 230 / 255)
        guard let output = inked.outputImage else { return nil }
        return CIContext().createCGImage(output, from: output.extent)
    }
}
