import Foundation
import RibbonCore

// The words for who a link lets in (A79): what it does, the asking, and
// taking somebody out.

extension Copy {
    // MARK: What a link does

    /// Under the link, before it is sent. A link for one other person works
    /// once; any other asks.
    static func whatTheLinkDoes(_ door: RoomDoor, asks: Bool, alone: Bool) -> String {
        if !asks { return "The link works once. After that, nobody else can use it." }
        if door == .leader { return "Whoever opens it asks to join. Only you can let them in." }
        return alone
            ? "Whoever opens it asks to join, and you let them in."
            : "Whoever opens it asks to join, and one of you lets them in."
    }
    /// Beside the code, under the button that sends the link (A84).
    static let scanTheInvite = "Together now? They can point their camera at this."
    static let inviteCodeLabel = "Invite code, for a camera"
    static let getANewLink = "Get a new link"
    static let oldLinkIsDead = "Done. The old link doesn't work any more."
    static let linkNotReady = "The link isn't ready yet. Check your connection and try again."

    // MARK: Who a new group is for

    static let whoIsItFor = "Who is it for?"
    static let forOneDetail = "The link works once"
    static let forGroupDetail = "They ask, and any of you lets them in"
    static let forYouthDetail = "They ask, and only you let them in"

    // MARK: Asking by a link

    static let theyLetYouIn = "They'll see your name, and let you in."
    static let youveAsked = "You've asked to join"
    static func youveAskedBody(_ name: String?) -> String {
        "\(name.map { "\($0) will" } ?? "They'll") see your name and let you in. The group shows up here once they do."
    }
    static let readMeanwhile = "Read on your own for now"
    static let alreadyInIt = "You're already in this group."
    static let openIt = "Open it"
    static func youreIn(_ group: String) -> String { "You're in \(group)" }
    static let youreInDetail = "They let you in"

    // MARK: Who lets people in, and who has come

    static func letsPeopleIn(_ name: String?) -> String { "\(name ?? "The leader") lets people into this group" }
    static let onlyTheLeader = "Only the leader can let people in."
    static let askIsGone = "They aren't asking any more."
    static func justJoined(_ name: String) -> String { "\(name) just joined" }
    static let justJoinedDetail = "Not who you expected? You can remove them."
    static func remove(_ name: String) -> String { "Remove \(name)" }
    static func removeQuestion(_ name: String) -> String {
        "Remove \(name) from this group? Any invite link you've sent stops working too."
    }
    static let removeKeepingNotes = "Remove, keep what they left"
    static let removeAndNotes = "Remove, delete all they left"

    // MARK: On the lock screen, the same as push/index.ts

    static func notifJoined(_ name: String) -> String { "\(name) joined" }
    static func notifAsked(_ name: String) -> String { "\(name) asked to join" }

    // MARK: What's new

    static let whatsNewWhoComesInTitle = "Your link lets in who you meant"
    static let whatsNewWhoComesInBody =
        "An invite for one person works once. In a group, people ask and you let them in. You can get a new link or remove someone any time."
}
