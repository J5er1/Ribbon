import Foundation
import UIKit
import RibbonCore

// Every user-facing string, in one place, so the voice rules (§10) can be
// audited: short sentences, second person, no exclamation points, never
// name the person who hasn't done a thing, say the true small thing.
//
// Never used anywhere: streak · don't break the chain · accountability
// partner · engagement · daily challenge · crush it · level up · unlock ·
// rewards · devotional journey · spiritual walk · community · you missed
// yesterday · get back on track.
//
// One file, both platforms: Android's `Copy.kt` carries the same strings in
// the same order, and a line added to one is added to the other in the same
// change. Where the two differ it is the platform's noun (App Store / Google
// Play; phone / tablet) and nothing else.

enum Copy {
    // MARK: Onboarding (S17 / §6.1)
    static let tagline = "Read it together."
    static let whoIsReading = "Who's reading with you?"
    static let startARoom = "Start a group"
    static let haveAnInvite = "I have an invite"
    static let yourName = "Your name"
    /// The name field's own control, in the joiner's voice (S16/S17).
    static let thatsMe = "That's me"
    static let portraitReason = "They'll see your face when you're reading."
    static let addAPortrait = "Add a portrait"
    /// The same control, said to somebody who already has a face behind it.
    static let changeYourPortrait = "Change your portrait"
    /// What tapping your own name does, for a screen reader — the room
    /// header names its two doors the same way.
    static let editsYourName = "Edits your name"
    static let skipPortrait = "Not now"
    static let inviteSend = "Send this to the person you're reading with."
    static let inviteLater = "Invite later"
    static let pickABook = "Pick something to read together"
    /// The same act as a control's name: what the unlit hearth does when it
    /// is tapped rather than pulled.
    static let pickABookControl = "Pick a book"
    static let firstRunHint = "Notes go in the margin. Hold a verse to leave one."

    /// The one time Ribbon asks about notifications, and it asks in context
    /// — the first time there is somebody whose note there could be (S19,
    /// ledger A34). Never on first launch, never with a system prompt first.
    static func tellYouWhen(_ name: String) -> String { "Tell you when \(firstName(name)) leaves a note?" }
    static let tellMe = "Tell me"
    static let dontTellMe = "Don't"

    // The tour (S17). Four cards, each the true small thing about one part
    // of the product, in the product's own words — no "gamified", no
    // "engagement", no durations (Law 2 holds on the tour too).
    static let walkthroughVisionTitle = "Read with someone."
    static let walkthroughVisionBody = "Read with one person, or a few. On the same couch, or four time zones away."
    static let walkthroughPresenceTitle = "See each other on the page."
    static let walkthroughPresenceBody = "When someone else is reading, you see them beside you on the page."
    static let walkthroughPresenceSample = "Ruth is reading right now"
    static let walkthroughNotesTitle = "Notes left behind."
    static let walkthroughNotesBody = "Leave a note at a verse, written or spoken. They find it when they get there."
    static let walkthroughNoteSample = "Left this for you"
    static let walkthroughFireTitle = "A fire you keep together."
    static let walkthroughFireBody = "One book is one fire. It catches, burns, goes steady, and is banked on a quiet day."
    static let walkthroughIntentTitle = "Who will you read with?"
    static let walkthroughIntentSpouse = "My spouse or partner"
    static let walkthroughIntentFriend = "A close friend"
    static let walkthroughIntentGroup = "A small study or family"
    static let walkthroughIntentSolo = "Starting on my own first"
    static let alreadyHaveAccount = "Already have an account? Sign in"
    static let continueTour = "Continue"
    static let skipTour = "Skip"
    static let getStarted = "Get Started"

    // MARK: The room (S01)

    /// The hearth's greeting, by the hour on this phone (ledger A48). The
    /// first name only: a greeting that says your whole name is a form
    /// letter.
    static func greeting(_ name: String?, hour: Int) -> String {
        let part: String
        switch hour {
        case 5...11: part = "Good morning"
        case 12...16: part = "Good afternoon"
        default: part = "Good evening"
        }
        guard let name, !name.trimmingCharacters(in: .whitespaces).isEmpty else { return "\(part)." }
        return "\(part), \(firstName(name))."
    }
    static let leftForYou = "Left for you"
    static let theShelf = "The shelf"
    /// The room's jar (I46): every book it has finished, kept in one jar.
    /// Said by name, never counted.
    static func theJarSpoken(_ books: [String]) -> String {
        books.isEmpty ? "The jar" : "The jar: " + books.joined(separator: ", ")
    }
    static let opensTheJar = "Opens every book this group has finished"
    static let theJarLede = "Every book this group has finished, kept in one jar."
    /// The one gesture the front door teaches, said once until it has been
    /// done (ledger A48).
    static let pullTheFireUp = "Pull the fire up to open the book"
    static let firstFireHint = "Whatever you pick becomes a fire. A short book makes a small one."
    static let anOpenSeat = "An open seat. Invite someone."
    static func continueIn(_ book: String) -> String { "Continue in \(book)" }
    static func begin(_ book: String) -> String { "Begin \(book)" }
    static let inviteStillOut = "The invite is still out."
    static let sendItAgain = "Send it again"
    static let markAQuietDay = "Mark a quiet day"
    // The foot's drawer (I47).
    static let moreForThisBook = "More for this book"
    static let open = "open"
    static let quietDayDetail = "The fire is banked for the group today."
    static let quietDayHold = "Hold to bank the fire for the group today."
    static let quietDayMarked = "You marked today quiet."
    static let startAnotherBook = "Start another book"
    // The chooser's way to the books of rooms you are no longer in (I47).
    static let readBeforeElsewhere = "Read before, elsewhere"
    // Putting a book on the shelf, and taking it off (I47), each asked.
    static func putOnTheShelfQuestion(_ book: String) -> String {
        "Put \(book) on the shelf? Its fire becomes an ember in the group's jar, for everyone."
    }
    static let takeOffTheShelf = "Take it off the shelf"
    static func takeOffTheShelfQuestion(_ book: String) -> String {
        "Take \(book) off the shelf? It goes from the jar for everyone in the group, with every note and mark left in it."
    }
    static let takeItOff = "Take it off"
    static let keepIt = "Keep it"
    static let notYet = "Not yet"
    static let readBeforeElsewhereLede = "Books you finished in groups you have left. Each keeps its record here, and any of them can be read again in this group."
    static let startAnotherDetail = "Choose the group's next book."
    static let whatIsBehindTheRibbon = "What is behind the ribbon"
    static let whatIsBehindTheRibbonDetail = "Where everyone is, and what has been left."
    static func leftYouNotes(_ names: [String]) -> String {
        let who = names.count <= 1 ? (names.first ?? "") : names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "")
        return "\(who) left you notes."
    }
    static let roomPaused = "The group is paused. It can be started again any time."
    static func readRecently(_ name: String, _ phrase: String) -> String { "\(name) read \(phrase)" }
    static func leftYouANote(_ name: String, _ verse: String) -> String { "\(name) left you a note at \(verse)" }
    static func leftYouAVoiceNote(_ name: String, _ verse: String) -> String { "\(name) left you a voice note at \(verse)" }
    static func bankedTheFire(_ name: String) -> String { "\(name) banked the fire" }

    /// What the room header's two controls do, for a screen reader. iOS
    /// states the consequence (a hint); Android's click label states the
    /// action. Same fact, each platform's grammar.
    static let opensYourRooms = "Opens your groups"
    static let opensYourAccount = "Opens your account and settings"
    // The room's foot (I47): the book's ribbon, your rooms, and you.
    static let pullTheRibbon = "pull the ribbon"
    static let pullTheRibbonHint = "Or pull the ribbon up"
    static let roomIsPausedShort = "Paused"
    static func chapterLine(_ chapter: Int) -> String { "Chapter \(chapter)" }
    static func yourRoomsSpoken(_ room: String) -> String { "\(room). Your groups" }
    static let youAndYourSettings = "You, and your settings"

    // MARK: Reading (S02–S06)

    /// The fire's state as a sentence, for a screen reader — never a
    /// percentage, never a count (§11, Law 2). The small caps under the fire
    /// say the bare word; anything that has to *speak* it says this.
    static func fireIs(_ stateName: String) -> String { "The fire is \(stateName)." }
    /// A verse, read out: its number first, so a reader can find it again.
    static func verseSpoken(_ verse: Int, _ body: String) -> String { "Verse \(verse). \(body)" }
    /// The margin's mark, read out: whose, at which verse, and whether it
    /// has been found — never how many (ledger A38).
    static func marginNotes(authors: [String], verse: Int, several: Bool, unfound: Bool) -> String {
        let who = authors.isEmpty ? "you" : authors.joined(separator: " and ")
        let noun = several ? "Notes" : "Note"
        return "\(noun) from \(who), verse \(verse)" + (unfound ? ", not yet found" : "")
    }
    /// A verse's two tap equivalents (§11): what is at it, and leaving
    /// something there yourself.
    static let openWhatsHere = "open what's here"
    static let leaveSomethingHere = "leave something here"
    static let closeTheBook = "Close the book"
    /// The reading surface's own small controls, kept here for the same
    /// reason as everything else: one file, both platforms.
    static let transcript = "transcript"
    static let leaveIt = "leave it"
    static let openSettings = "open settings"
    static let share = "share"
    static func isWithYou(_ name: String) -> String { "\(name) is with you" }
    static let backToWhereYouWere = "back to where you were"
    static let readQuietly = "read quietly"
    static let onlyYouCanSeeYou = "only you can see you"
    static let hereButStill = "here, but still"
    static let readingQuietlySpoken = "Reading quietly. Only you can see you."
    static let whosHere = "who's here"
    static let recordingAVoiceNote = "Recording. Leave it, or take it back."
    /// The presence line as a sentence (ledger A48): one name, then the
    /// rest, never a list of pills.
    static func personIsReading(_ name: String) -> String { "\(name) is reading" }
    static func personIsHereButStill(_ name: String) -> String { "\(name) is here, but still" }
    static func alsoHere(_ base: String, _ others: [String]) -> String {
        base + ", with " + others.joined(separator: " and ")
    }
    static let follow = "Follow"
    /// A portrait in the presence form, for a screen reader: what the tap
    /// does, as a consequence (Android's click label says "Follow"). The
    /// hold is not described — it is an action of its own, "Thinking of
    /// you", as it is on Android (§11: every gesture has an equivalent that
    /// is not a gesture).
    static let followsThem = "Follows them"
    static let dismiss = "dismiss"

    /// The two ends of a highlight, as controls (§11, ledger A41g). Each has
    /// a verse and a word step either way, so a mark can be made and moved
    /// without a drag.
    static let whereTheMarkStarts = "Where the mark starts"
    static let whereTheMarkEnds = "Where the mark ends"
    static let aVerseFurtherOn = "A verse further on"
    static let aVerseBack = "A verse back"
    static let aWordFurtherOn = "A word further on"
    static let aWordBack = "A word back"

    static let transcriptComing = "Transcript coming"
    static let noTranscript = "No transcript for this one."
    static let tryAgain = "Try again"
    static let showsTheTranscript = "show the transcript"
    static let hidesTheTranscript = "hide the transcript"
    static let playTheVoiceNote = "Play the voice note"
    static func noteFrom(_ name: String, _ body: String) -> String { "Note from \(name). \(body)" }
    static func voiceNoteFrom(_ name: String, _ transcript: String) -> String { "Voice note from \(name). \(transcript)" }
    static let sendItNow = "send it now"
    static let write = "write"
    static let speak = "speak"
    static let takeBack = "take back"
    /// The composer's prompt. Not "Type a note": what you want to say.
    static let whatYouWantToSay = "What you want to say"
    static let releaseToLeaveIt = "release to leave it"
    static let letGoToDiscard = "let go to discard"
    static func inkNamed(_ name: String) -> String { "\(name) ink" }
    static let edit = "edit"
    static let remove = "remove"
    static let newNotesNeedTheRoom = "New notes need the group started again."
    /// The third person arriving turns colour into identity (§4.5). Said
    /// once, in the room, as a row you can act on.
    static let pickAnInk = "Colour is a person now. Pick your ink."

    /// S06 · the original (A60): the leave toolbar's third verb, named for
    /// the language under the selection — never "the original", which is
    /// a word for the docs. Lower-case; the toolbar sets it in small caps.
    static func originalVerb(_ language: OriginalLanguage) -> String { "the \(language.rawValue)" }
    /// S06 · native selection (A62): the toolbar's way to the whole verse,
    /// shown while an end of the selection is part of a verse. Lower-case;
    /// set in small caps. A long-press selects a word now; this, or a tap on
    /// the verse's number, selects the verse.
    static func wholeVerseVerb(several: Bool) -> String { several ? "the verses" : "the verse" }
    /// S06 · the original (A60): the panel's heading, set in small caps —
    /// "the Greek · John 1:1".
    static func originalHeading(_ language: OriginalLanguage, _ address: String) -> String {
        "the \(language.rawValue.capitalized) · \(address)"
    }
    /// S06 · the original (A60): the honest fallback (A41g's), said where
    /// it happens. The version is its display name, "World English".
    static func originalWholeVerse(_ version: String) -> String {
        "The \(version) isn’t matched word for word here, so this is the whole verse."
    }
    /// S06 · the original (A60): a word your version folds into another,
    /// such as the Greek article, which no English word says by itself.
    static let originalNotOnItsOwn = "not said on its own"
    /// S06 · the original (A60): the heading over how each version read in
    /// the room says the same words.
    static let originalInThisRoom = "In this group"
    /// S06 · the original (A60): who reads a version, when it is you.
    static let originalYou = "you"
    /// S06 · the original (A62): names and versions said together, the way
    /// a person would — "Ruth", "you and Ruth", "you, Ruth and Caleb". No
    /// leading "the" before a version's name.
    static func listed(_ items: [String]) -> String {
        guard let last = items.last else { return "" }
        guard items.count > 1 else { return last }
        return items.dropLast().joined(separator: ", ") + " and " + last
    }
    /// S06 · the original (A62): the label over your own words in "In this
    /// room" — your version, and any here that say the same — set in small
    /// caps: "Yours · Berean Standard and American Standard".
    static func roomYours(_ versions: [String]) -> String { "Yours · \(listed(versions))" }
    /// S06 · the original (A62): the end of a row of names past three faces —
    /// "you, Caleb, Faith and others". Never a number.
    static let roomAndOthers = "and others"
    /// S06 · the original (A62): the whole section, when the one other
    /// person here says the selection as you do.
    static func roomOneAgrees(_ name: String) -> String { "\(name) reads these words as you do." }
    /// S06 · the original (A62): the whole section, when every version here
    /// says the selection as yours does.
    static let roomAllAgree = "Everyone here reads these words as you do."
    /// S06 · the original (A60): a licensed version somebody here reads
    /// that has not streamed to this device. S11 says it too (A74), in a
    /// highlight's quote on a finished book's record, when its chapter in
    /// your licensed version is not here and will not come.
    @MainActor static var originalNotOnThisPhone: String { "Not on this \(deviceNoun) yet." }
    /// S06 · the original (A60): a word's dictionary number, small and
    /// secondary under its definition.
    static func originalStrongs(_ number: String) -> String { "Strong’s \(number)" }
    /// S06 · the original (A60): a verse's third VoiceOver action, beside
    /// "open what's here" and "leave something here". It lifts the verse
    /// and opens the panel.
    static let originalAction = "the original words"
    /// S06 · the original (A60): one original word, read out — how to say
    /// it, what your version says for it, its grammar. A part the word does
    /// not have is left out rather than read as an empty sentence.
    static func originalWordSpoken(_ translit: String, _ rendering: String, _ grammar: String) -> String {
        [translit, rendering, grammar]
            .filter { !$0.isEmpty }
            .map { "\($0)." }
            .joined(separator: " ")
    }
    /// S06 · the original (A60): what the original line over the toolbar
    /// does, for VoiceOver (§7.5).
    static let originalLineAction = "opens the original words"

    // Reflection cards (§4.6, S08/S09)
    static let cardOpensWhenEveryoneHasAnswered = "This opens when everyone has answered."
    static let setItDown = "set it down"
    static let editYourAnswer = "Edit your answer"
    static let answer = "Answer"
    static let keepWhatIHad = "Keep what I had"
    static let yourAnswer = "Your answer"
    static func cardSealedSpoken(_ question: String) -> String { "\(question). \(cardOpensWhenEveryoneHasAnswered)" }
    static func cardOpenSpoken(_ question: String) -> String { "\(question). The card is open." }
    static func answerFrom(_ name: String, _ answer: String) -> String { "\(name) answered. \(answer)" }

    // The room's own question (A75). Whose it is is said, as "Ruth banked
    // the fire" is: asking is done in the open.
    static let askTheRoom = "Ask the group a question"
    static let askTheRoomField = "Your question for the group"
    static let yourQuestion = "Your question"
    static func questionFrom(_ name: String) -> String { "\(name)'s question" }
    static let someoneAskedFirst = "Someone in the group asked one here first."

    // MARK: The shelf and embers (S10/S11)
    static let startAnother = "Start another"
    static let oneDayThisIsABook = "One day this is a book."
    static let readItAgain = "Read it again"
    static let straightThrough = "You read this one straight through."
    static func sharedNote(_ verse: String, _ body: String) -> String { "\(verse) — \(body)" }
    static let putItOnTheShelf = "Put it on the shelf"
    static func finishedTogether(_ book: String) -> String { "You finished \(book) together" }
    static let theFireSettlesIntoAnEmber = "The fire settles into an ember."

    // MARK: A person (S12)
    static func whatTheyLeft(_ name: String) -> String { "What \(name) left" }
    static func aVoiceNoteAt(_ verse: String) -> String { "Voice note at \(verse)" }
    static func aNoteAt(_ verse: String) -> String { "Note at \(verse)" }
    static let whatYouLeft = "What you left"
    static let nothingLeftHereYet = "Nothing left in this group yet."
    static let notYetFound = "not yet found"
    static func inkSpoken(yours: Bool, _ ink: String) -> String { (yours ? "Your ink" : "Their ink") + ", " + ink }
    /// A person whose name this phone has never learned, or who has
    /// deleted their account and left their notes behind (§6.8).
    static let someone = "Someone"
    static let changeYourInk = "Change your ink"
    static let leaveThisRoom = "Leave this group"
    static let leaveRoomConfirm = "Leave this group? You'll keep the books on your shelf."
    static let leaveNotesQuestion = "Leave your notes behind? They were left for the other person."
    static let leaveThem = "Leave them"
    static let takeThemBack = "Take them back"
    static let stay = "Stay"
    /// Picking an ink when colour is identity (§4.5, §6.7).
    static let yourInk = "your ink"
    static func inkSwatchSpoken(_ name: String, yours: Bool, taken: Bool) -> String {
        name + (yours ? ", yours" : "") + (taken ? ", taken" : "")
    }

    // MARK: The chooser (S13)
    static let goodPlacesToStart = "Good places to start together"
    static let nothingMatches = "Nothing matches that."
    /// Note search's prompt, on the shelf (S23) — the book's own words for
    /// it: finding "something someone said".
    static let findSomethingSaid = "Something someone said"
    /// A note found by a search, read out: where, and who (never how many).
    static func noteFound(_ verse: String, by name: String) -> String { "\(verse), from \(name)" }
    static let search = "Search"
    /// A book as the chooser speaks it: its name and the fire it makes,
    /// which is a scale, not a number (Law 2).
    static func bookIsAFire(_ book: String, scale: String, onShelf: Bool = false) -> String {
        "\(book), a \(scale) fire" + (onShelf ? ", on your shelf" : "")
    }

    // MARK: Rooms (S14/S15/S16)
    static let startARoomControl = "Start a group"
    static let you = "You"
    static let paused = "paused"
    static let roomName = "Group name"
    /// The room-name field's placeholder: naming a room is never required.
    static let optional = "Optional"
    /// The link, handed to whatever the two of them already use to talk
    /// (S15). The control says exactly what happens.
    static let sendTheInvite = "Send the invite"
    static let nameThisRoom = "Name this group"
    static let roomHoldsTwelve = "A group holds twelve. Start another for the rest."
    /// The same fact, said to the person arriving — "the rest" are the
    /// inviter's people, not theirs.
    static let roomFullForJoiner = "This group is full. Ask them to start another."
    static let inviteExpired = "This invite has expired. Ask for a new one."
    /// "We couldn't find" was the app talking about itself. The invite is
    /// what is gone.
    static let inviteNotFound = "That invite isn't there any more. Ask for a new one."
    static func wantsToReadWithYou(_ name: String) -> String { "\(name) wants to read with you." }
    static let join = "Join"
    static let someoneWantsToReadWithYou = "Someone wants to read with you."
    /// Joining a second room as the person this phone already is (S16,
    /// ledger A37): the name is stated and can be declined, never re-asked.
    static func joiningAs(_ name: String) -> String { "You'll join as \(name)." }
    static let joinAsSomeoneElse = "Join as someone else"
    /// The held beat while the invite is fetched (S16) — the wordmark, in
    /// the quietest voice there is, because nothing in Ribbon is visibly
    /// loading (§8).
    static let wordmark = "ribbon"
    /// The join in flight, said once and quietly.
    static let joining = "joining"
    /// A dead end, and the menu, still need their own way out — not only the
    /// swipe. (The line-spacing picker's "Close" is a measure, not a way
    /// out, and stays its own word.)
    static let close = "Close"
    static let inviteNeedsSignIn = "Sign in first, so the link can bring them to your group."
    static let pasteInvitePrompt = "Paste the link they sent you"
    static let thatLinkIsntAnInvite = "That doesn't look like an invite link."
    /// The line over the paste field (S15/S17). The link is the whole
    /// mechanism: tapping it is the way in, and pasting is only there for
    /// when the link was sent somewhere this device can't tap it from.
    static let openTheLink = "Open the link they sent you. It brings you straight into their group."
    /// The quiet way out of the invite question, and out of every dead end
    /// in the join thread (S16/S17) — never a step without a way out.
    static let startARoomInstead = "Start a group instead"

    // MARK: Being found (A72) — a room that everyone in it has opened, a
    // person who chose to be seen, and a stranger asking. Nobody walks in,
    // nobody is told no, and nothing here is ever a number.
    static let findARoom = "Find a group"
    static let findARoomLede = "Groups whose people have chosen to be found. Ask, and anyone inside can let you in."
    static let findPrompt = "A book, or a group's name"
    static let noRoomIsOpenYet = "No group is open to be found yet."
    static let nothingOpenMatches = "Nothing open matches that."
    static let people = "People"
    static let openRooms = "Open groups"
    /// A found room with no name, called by the people in it who chose to
    /// be found — "Ruth, Ann and Sam" — or, with nobody, by what it is.
    static func roomOf(_ names: [String]) -> String {
        switch names.count {
        case 0: return "A group with no name"
        case 1: return names[0]
        default: return names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
        }
    }
    static func readingBook(_ book: String) -> String { "Reading \(book)" }
    static let askToJoin = "Ask to join"
    /// A found room you have asked into, marked on its tile in small caps.
    static let asked = "asked"
    static let askLinePrompt = "Say something, if you like"
    static let ask = "Ask"
    static let youAsked = "You asked. Anyone in the group can let you in."
    static let takeBackYourAsk = "Take back your ask"
    static let foundRoomIsFull = "This group is full."
    static let roomIsNotOpen = "This group isn't open any more."
    static let askNeedsBeingFound = "To ask, let yourself be found first, so the group can see who is asking."
    static let askedEnough = "You have asks waiting already. Take one back to ask here."
    static let beingFound = "Being found"
    static let beingFoundSub = "Whether people outside your groups can find you"
    /// Being found's state on its row in You, in small caps.
    static let on = "on"
    static let off = "off"
    static let beingFoundLede = "Off unless you turn it on. When it is on, anyone on Ribbon can find your name, your face and one line in your own words. Nothing else: not your groups, not your notes."
    static let letPeopleFindYou = "Let people find you"
    static let thirteenOrOlderQuestion = "Being found is for people thirteen or older."
    static let iAmThirteenOrOlder = "I'm thirteen or older"
    static let yourLine = "Your line"
    static let yourLinePrompt = "One line in your own words"
    static let peopleYouveBlocked = "People you've blocked"
    static let unblock = "Unblock"
    /// The room's own switch (A72). A yes alone opens nothing: the room
    /// opens once everyone in it has said yes, and who has not is never
    /// named.
    static let letThisRoomBeFound = "Let this group be found"
    static let roomOpensWhenEveryone = "Found only once everyone in it says yes."
    static let youSaidYesWaiting = "You said yes. It opens once everyone has."
    static let roomIsOpen = "Open. People can find it and ask to join."
    static let aLineAboutThisRoom = "A line about this group"
    static let roomLinePrompt = "What you're reading, and who is welcome"
    static func askedToJoin(_ name: String) -> String { "\(name) asked to join." }
    static let letThemIn = "Let them in"
    static let notNow = "Not now"
    static let roomsTheyveOpened = "Groups they're in"
    static let block = "Block"
    static func blockQuestion(_ name: String) -> String {
        "Block \(name)? You stop seeing each other outside the groups you share. Neither of you is told."
    }
    static let report = "Report"
    static let reportThisRoom = "Report this group"
    static let reportQuestion = "Tell the people who run Ribbon about this? Nobody else sees it."
    static let reported = "Thank you. It has been passed on."

    // MARK: Closing a room (§6.8, A73) — everyone agrees, or a month of
    // quiet and one person asks. No retention offer, no "are you sure?
    // you'll lose everything": nothing is lost, and everyone keeps the shelf.
    static let closeThisRoom = "Close this group"
    static let closeQuestion = "Close this group? It closes once everyone in it has said yes, and everyone keeps the whole shelf as a file."
    static let closeQuestionQuiet = "This group has been quiet for a month, so it closes now, for everyone. Everyone keeps the whole shelf as a file."
    static let closeQuestionNow = "Everyone else in this group has said yes, so it closes now, for everyone. Everyone keeps the whole shelf as a file."
    static let youAskedToClose = "You asked to close this group. It closes once everyone has."
    static let takeItBack = "Take it back"
    static let closedRooms = "Groups that have closed"
    static let keepTheShelf = "Keep the shelf"
    static let keepTheShelfSub = "Every book, note, mark and card, as a file"

    // MARK: The chapter list and the ribbon (ledger A30/A31)
    static let chapters = "Chapters"
    static let goThere = "Go there"
    static let theRibbon = "The ribbon"
    /// The ribbon offered, never applied: who left it and where. Nobody is
    /// behind — the sentence holds one address and never the reader's own.
    static func ribbonIsAt(_ who: String?, _ reference: String) -> String {
        guard let who else { return "The ribbon is at \(reference)." }
        return "\(who) left the ribbon at \(reference)."
    }
    static func youLeftTheRibbonAt(_ reference: String) -> String { "You left the ribbon at \(reference)." }
    // What is behind the ribbon (I47).
    static let theRibbonSpoken = "The ribbon: where everyone is, and what the group has left"
    static let ribbonListLede = "Where everyone is, and what the group has left in the book."
    static let whereEveryoneIs = "Where everyone is"
    static func inThis(_ heading: String) -> String { "In \(heading)" }
    static func elsewhereIn(_ book: String) -> String { "Elsewhere in \(book)" }
    static let nothingLeftInThisChapterYet = "Nothing has been left in this chapter yet."
    static let readingNow = "reading now"
    static let notStartedYet = "not started yet"
    static func whereItWasLeft(by who: String?) -> String {
        guard let who else { return "where you left it" }
        return "where \(who) left it"
    }
    static func noteBy(_ who: String, voice: Bool) -> String {
        who == you ? (voice ? "Your voice note" : "Your note") : (voice ? "A voice note from \(who)" : "A note from \(who)")
    }
    static func highlightedBy(_ who: String) -> String { who == you ? "You marked it" : "Marked by \(who)" }
    static func chapterYouAreHere(_ heading: String) -> String { "\(heading), where you are" }
    static func chapterHasRibbon(_ heading: String) -> String { "\(heading), where the ribbon is" }
    static func chapterYouAreHereWithRibbon(_ heading: String) -> String { "\(heading), where you are and where the ribbon is" }

    // MARK: The menu (S14 + S18 — two root screens, ledger A29)
    static let rooms = "Groups"
    static let thisRoom = "This group"
    static let account = "Account"
    static let roomLede = "Who is in it, what it tells you, and the groups you are in."
    static let yourRooms = "Your groups"
    static let howYouRead = "How you read"
    @MainActor static var thisPhone: String { "This \(deviceNoun)" }
    static let yourAccount = "Your account"
    static let yourFaceReason = "Your name and face are what the group sees."
    static let addAPortraitReason = "Your name and face are what the group sees. Tap to add one."
    static let tapToChange = "Tap to change"
    /// Inviting someone to the room you are already in (S15). The room
    /// screen's own line only appears while a room of one still has its
    /// first invite out; this is the way in from two members to twelve.
    static let inviteSomeone = "Invite someone"
    /// Accepting an invite to another room when you already have one (S16).
    /// The tapped link does this by itself; this is the same door, for a
    /// link that landed somewhere this phone can't tap it from.
    static let joinWithAnInvite = "Join with an invite"
    /// The line over the menu's paste field. Onboarding's `openTheLink`
    /// tells you to open the link, which is exactly what a person standing
    /// here could not do — the link landed on a laptop, or in a thread this
    /// phone can't open. So this one states the fact and lets the field's
    /// own prompt do the asking.
    static let theLinkBringsYouIn = "The link they sent you brings you into their group."
    /// The room with no name and no members but you (S15) — a room is
    /// named by whoever is in it, and until somebody is, this.
    static let yourRoom = "Your group"
    /// The way back out of a pushed screen: the name the drawn chevron
    /// answers to, and the word on the menu's own way out of a dead invite.
    static let back = "Back"

    // MARK: Sign-in (§6.10) — an emailed code, no passwords.
    static let accountReason = "An account carries your group between phones."
    static let yourEmail = "Your email"
    static let sendTheCode = "Send the code"
    static let codeOnItsWay = "A code is on its way to your email."
    static let theCode = "The code"
    static let signIn = "Sign in"
    // Passkeys (§6.10 — "a passkey where available, an emailed code
    // otherwise"). Always an addition to the code, never a replacement, so
    // the words offer rather than instruct.
    static let useAPasskey = "Use a passkey"
    static let addAPasskey = "Add a passkey"
    static let passkeyReason = "Then signing in is your face or your PIN, on any phone."
    /// The true small thing, said once, where the reason used to be. Nothing
    /// in Ribbon congratulates anybody.
    static let passkeyAdded = "This phone can sign you in now."
    /// S25's shape: name what happened, name what didn't, and leave the one
    /// thing that still works in front of them.
    static let passkeyDidntWork = "That passkey didn't work. The emailed code still does."
    static let passkeyWasntAdded = "Adding the passkey didn't finish. You can try again."
    /// What the button does, not whose service it is. Nobody signing in
    /// knows what an Auth0 is (ledger A46).
    static let signInInABrowser = "Continue in a browser"
    static let auth0DidntWork = "Signing in didn't finish. The emailed code still does."
    /// The code didn't arrive, or arrived too late to use (S16/§6.10).
    static let sendANewCode = "Send a new code"
    /// The quiet way out of the sign-in thread, wherever it is offered —
    /// never a wall (§6.1, §6.10).
    static let neverMind = "Never mind"

    // MARK: Settings (S18–S22)

    // What each settings door leads to, under its title (ledger A23).
    /// S20 (A68): what Text is about, now that the page has more to set
    /// than a subtitle can list.
    static let textSub = "Translation, typeface, and how the page is set"
    static let notificationsSub = "Per group, and your quiet hours"
    @MainActor static var downloadsSub: String { "What Scripture is held on this \(deviceNoun)" }
    static let planSub = "What your group has"
    // The lede under each screen's title: what the screen is, in a sentence.
    static let textLede = "How Scripture sets on the page."
    /// Said under the version, S20 (A60, reversing A42): it is yours again,
    /// and the second sentence is why that costs the room nothing. It names
    /// no one.
    static let translationIsYours = "Yours alone. A mark lands on the same words in theirs."
    static let thePageIsYours = "Yours alone. Nobody else's page moves."
    static let notificationsLede = "Every group asks for something different. These are per group."
    static let planLede = "What your group has."
    @MainActor static var downloadsLede: String { "What is on this \(deviceNoun), and what isn't." }
    static let thePage = "The page"
    static let typeface = "Typeface"
    static let notesLeftForYouSub = "When they leave one at a verse."
    static let cardsOpenSub = "When everyone has answered."
    static let whenTheyOpenTheBookSub = "So you can read at the same time."
    static let thinkingOfYouSub = "A touch on the shoulder. No words."
    static let textSizeSub = "Scripture only. Everything else stays where it is."
    static let lineSpacingSub = "How much air between the lines."
    /// S20 (A68): Literata's own weight, drawn, never a bold laid on top.
    static let weightSub = "How much ink each letter carries."
    static let letterSpacingSub = "Room between the letters. A line holds fewer of them."
    static let marginsSub = "Room either side of the words. At the largest sizes the words keep it."
    /// S20 (A68): prose only; a poem is already set line by line.
    static let verseLinesSub = "Easier to find your place. Poetry keeps its own lines."
    /// S20 (A68): only the numbers' ink changes, so nothing on the page moves.
    static let clearNumbersSub = "Brighter, so a verse is quick to find."
    static let redLetterSub = "Where the text marks them."
    @MainActor static var bundledSub: String { "On this \(deviceNoun) already, whole." }
    @MainActor static var streamsSub: String { "Streams. The book you are in stays on the \(deviceNoun)." }
    /// iOS isn't passing these on (S19): the switch lives in Settings, and
    /// the app can only point at it.
    static let iOSIsNotPassingTheseOn = "iOS isn't passing these on."
    static let openIOSSettings = "Open Settings"

    static let textAndTranslation = "Text"
    static let notifications = "Notifications"
    static let downloads = "Downloads"
    static let plan = "Plan"
    static let signOut = "Sign out"
    static let signingOut = "Signing out"
    /// Asked only when something here has not reached the account (A83).
    static let signOutUnsentQuestion = "Some of what you've done here hasn't been saved to your account yet. Sign out and lose it?"
    static let signOutAnyway = "Sign out anyway"
    static let deleteAccount = "Delete account"
    static let translation = "Translation"
    static let textSize = "Text size"
    static let lineSpacing = "Line spacing"
    /// S20 (A68): the weight control's title, and its name to a screen reader.
    static let weight = "Weight"
    static let letterSpacing = "Letter spacing"
    static let margins = "Margins"
    /// S20 (A68): says what happens, in the page's own terms.
    static let verseLines = "A new line for every verse"
    /// S20 (A68): the numbers, not the verses, are what change.
    static let clearNumbers = "Clearer verse numbers"
    static let redLetter = "Words of Jesus in red"
    static let notesLeftForYou = "Notes left for you"
    static let cardsOpen = "The cards open"
    static let whenTheyOpenTheBook = "When they open the book"
    static let thinkingOfYou = "Thinking of you"
    static let quietHours = "Quiet hours"
    static let startTheRoomAgain = "Start the group again"
    /// S22 (A71): free for now, every room and every book.
    static let freeForNow = "Ribbon is free for now: every group, of two or of twelve, and every book."
    static let manageInStore = "Manage in the App Store"

    /// The three stops of the line-spacing control (S20). "Close" here is a
    /// measure of leading, not a way out — it is a different word from
    /// `close`, which happens to be spelled the same.
    static let lineSpacingClose = "Close"
    static let lineSpacingBook = "Book"
    static let lineSpacingOpen = "Open"
    /// S20 (A68): the three stops of the weight control, Book in the middle
    /// as it is for line spacing: the weight the page has always had.
    static let weightLighter = "Lighter"
    static let weightBook = "Book"
    static let weightHeavier = "Heavier"
    /// Text (A69): each typeface in a line of its own.
    static let typefaceLiterataSub = "Drawn for long reading on a screen."
    static let typefaceSourceSerifSub = "Crisp and open, a little sturdier."
    static let typefaceGaramondSub = "The Garamond of printed Bibles."
    static let typefaceAlegreyaSub = "Warm, with the movement of a pen."
    static let typefaceAtkinsonSub = "Every letter distinct, for low vision."
    static func typefaceSub(_ id: String) -> String? {
        switch id {
        case PageFaces.literata.id: typefaceLiterataSub
        case PageFaces.sourceSerif.id: typefaceSourceSerifSub
        case PageFaces.ebGaramond.id: typefaceGaramondSub
        case PageFaces.alegreya.id: typefaceAlegreyaSub
        case PageFaces.atkinson.id: typefaceAtkinsonSub
        default: nil
        }
    }
    /// What quiet hours do not silence (S19): the one notification that is
    /// a touch rather than a sentence, said plainly so nobody is surprised
    /// by it.
    static let thinkingOfYouStillArrives = "Thinking of you still arrives, silently, as a touch."
    /// A licensed translation on the downloads list (S21). The book being
    /// read stays on the device and the rest doesn't — its license, not our
    /// design — so the row says what it does instead of a size.
    static let streams = "streams"
    /// S22 (A71): free for now, so there is no ask to place. What would
    /// change it is said where it would be said, and nowhere else.
    static let ifThatChanges =
        "If that ever changes, it will be said here, plainly. Scripture is never locked."
    /// Deleting the account asks §6.8's question — `leaveNotesQuestion` —
    /// and these are its two answers. Neither is the quiet one: deleting is
    /// deliberate either way, and the notes were left for the other person.
    static let deleteAndLeaveThem = "Delete, and leave them"
    static let deleteAndTakeThemBack = "Delete, and take them back"
    /// The wordmark and the build, in the quietest voice there is (S18) —
    /// the one line on that screen that is for us rather than for the
    /// reader.
    static func versionLine(_ version: String) -> String { "\(wordmark) \(version)" }
    /// Where the original words and their dictionary come from, and the
    /// face the Hebrew is set in (A60) — said once, under the version line,
    /// as quietly.
    static let originalCredit =
        "Hebrew and Greek: the Berean Standard Bible translation tables and the Westminster Leningrad Codex, public domain. Definitions: Strong’s Exhaustive Concordance (1890), public domain. Hebrew set in Noto Serif Hebrew (SIL Open Font License)."

    // MARK: The front of the book (A67) — You opens the way a Bible does:
    // the name on the flyleaf, a ribbon for each room, the shelf, and a
    // colophon at the end. Nothing here is a count.

    /// The flyleaf (A67): the section of ribbons under your name.
    static let yourRibbons = "Your ribbons"
    /// The flyleaf (A67): what the ribbons are, said once under them.
    static let yourRibbonsFootnote = "One for each group you read in, left where that group left it."
    /// The flyleaf (A67): a room's ribbon with no book open in that room.
    static let betweenBooks = "between books"
    /// The flyleaf (A67): one ribbon, spoken — the room, where its ribbon
    /// lies, and your ink there when ink is who you are in it.
    static func ribbonSpoken(_ room: String, _ place: String, ink: String?) -> String {
        guard let ink else { return "\(room). \(place)." }
        return "\(room). \(place). Your ink there is \(ink)."
    }
    /// The flyleaf (A67): what touching a ribbon does.
    static let goesToThatRoom = "Goes to that group"
    /// Your shelf (A67): every book you have finished, in every room.
    static let yourShelf = "Your shelf"
    /// Your shelf (A67): who a book was read with, by first name, the rest
    /// as "others" — never a number.
    static func shelfWith(_ names: [String], andOthers: Bool) -> String {
        "with " + listed(andOthers ? names + ["others"] : names)
    }
    /// Your shelf (A67): a room of three or more, said by its own name.
    static func shelfWithRoom(_ name: String) -> String { "with \(name)" }
    /// Your shelf (A67): one ember, spoken.
    static func emberSpoken(_ book: String, _ company: String?) -> String {
        guard let company else { return book }
        return "\(book), \(company)"
    }
    /// The colophon (A67): what the book is set in, the way a book's last
    /// page says it — your page's typeface (A69).
    static func colophonSetIn(_ face: String) -> String { "Set in \(face) and Alegreya Sans." }
    // You's colophon (I47): how your pages are set, each setting a word to
    // tap. Markdown, its links the places each is set.
    static let colophon = "Colophon"
    // The rooms page (I47): who is in the room, and how it is set.
    static func roomTitleLine(_ names: [String], reading book: String?) -> String? {
        guard names.count > 1 else { return book.map { "Reading \($0)." } }
        let people = names.count == 2
            ? "\(names[0]) and \(names[1])"
            : names.dropLast().joined(separator: ", ") + ", and " + (names.last ?? "")
        guard let book else { return people + "." }
        return "\(people), reading \(book)."
    }
    static let roomTold = "[What this room tells you](ribbon-room-menu://notifications), and when, is yours to say."
    static let roomPlan = "[What the room has](ribbon-room-menu://plan), and what it could, is on a page of its own."
    static func roomInk(_ ink: String) -> String { "In this room you write in [\(ink)](ribbon-room-menu://ink)." }
    static let colophonLede = "The last page of a book says how it was made. This is how yours is: tap an underlined word to change it."
    static let yourJarLede = "Every book you have finished, in every group."
    static func colophonPages(face: String, size: Int, version: String) -> String {
        "Your pages are set in [\(face)](ribbon-you://text) at [\(size) point](ribbon-you://text), from the [\(version)](ribbon-you://text)."
    }
    static let colophonKept = "Some versions are [kept on this phone](ribbon-you://downloads), to read without a connection."
    static let colophonTold = "[What Ribbon tells you](ribbon-you://notifications), and when, is yours to say."
    static func colophonFound(_ findable: Bool) -> String {
        findable
            ? "[Others can find you](ribbon-you://found) by your name."
            : "[No one can find you](ribbon-you://found) by your name."
    }
    /// Your name's colour (I47), in the colophon and its chooser.
    static func colophonName(_ colour: String) -> String {
        "The group greets you with your name in [\(colour)](ribbon-you://name)."
    }
    static let yourPicturesColour = "your picture's colour"
    static let ivory = "ivory"
    static let yourNameColour = "your name"
    static let nameFromYourPicture = "From your picture"
    static let nameIvoryUntilAPicture = "Ivory, until you have a picture"
    static let nameInIvory = "Ivory, as the page is written"
    static func nameColourSpoken(_ colour: String, yours: Bool) -> String {
        colour + (yours ? ", yours" : "")
    }
    static func colophonNew(_ version: String) -> String {
        "This is version \(version), and [what is new](ribbon-you://new) in it is a page of its own."
    }
    /// Text (A67): the verse every version is shown at.
    static func specimenAt(_ reference: String) -> String { "Each one shows \(reference) in its own words." }
    /// Text (A69): the verse every typeface is shown at.
    static func typefaceSpecimenAt(_ reference: String) -> String { "Each one sets \(reference) in its own letters." }
    /// Text (A67): the size, spoken — a measure of type, not of a person.
    static func textSizeValue(_ size: Double) -> String {
        let whole = size.rounded() == size
        return (whole ? String(Int(size)) : String(format: "%.1f", size)) + " point"
    }
    /// Text (A69): line spacing, spoken — the multiple, with its old name on
    /// one of the three stops it had.
    static func lineSpacingValue(_ hundredths: Int) -> String {
        let number = String(format: "%.2f", Double(hundredths) / 100)
        switch hundredths {
        case PageType.lineSpacingNamed[0]: return "\(number), \(lineSpacingClose)"
        case PageType.lineSpacingNamed[1]: return "\(number), \(lineSpacingBook)"
        case PageType.lineSpacingNamed[2]: return "\(number), \(lineSpacingOpen)"
        default: return number
        }
    }
    /// Text (A69): weight, spoken — never an axis number: the nearest of the
    /// three stops it had, and how many steps from it.
    static func weightValue(_ reading: NamedReading) -> String {
        let stop = [weightLighter, weightBook, weightHeavier][min(max(reading.index, 0), 2)]
        guard reading.offset != 0 else { return stop }
        let steps = abs(reading.offset) == 1 ? "1 step" : "\(abs(reading.offset)) steps"
        return "\(steps) \(reading.offset > 0 ? "heavier" : "lighter") than \(stop)"
    }
    /// Text (A69): letter spacing, spoken, in ems.
    static func letterSpacingValue(_ thousandths: Int) -> String {
        guard thousandths != 0 else { return "As set" }
        var number = String(format: "%.3f", Double(thousandths) / 1000)
        while number.hasSuffix("0") { number.removeLast() }
        return "\(number) em wider"
    }
    /// Text (A69): the margins, spoken.
    static func marginValue(_ points: Int) -> String {
        points == 0 ? "As set" : "\(points) point margins"
    }
    /// Notifications (A67): the words a switch's notification will use,
    /// spoken.
    static func notificationExampleSpoken(_ sentence: String) -> String { "It reads: \(sentence)" }
    /// Notifications (A67): the cards, in a room of two.
    static func cardsOpenSubNamed(_ name: String) -> String { "When you and \(name) have both answered." }
    /// Notifications (A67): the book opened, in a room of two.
    static func whenNameOpensTheBook(_ name: String) -> String { "When \(name) opens the book" }
    /// Notifications (A67): thinking of you, in a room of two.
    static func thinkingOfYouSubNamed(_ name: String) -> String { "A touch on the shoulder from \(name). No words." }
    /// Quiet hours (A67): the band's two ends, said as one line.
    static func quietHoursFromUntil(_ from: String, _ until: String) -> String { "From \(from) until \(until)" }
    /// Quiet hours (A67): both ends on the same minute.
    static let noQuietHours = "No quiet hours"
    /// Quiet hours (A67): what the band is for.
    static let quietHoursBandSub = "Drag either end of the night."
    /// Quiet hours (A67): the band's two handles, spoken.
    static let quietHoursBegin = "Quiet hours begin"
    static let quietHoursEnd = "Quiet hours end"
    /// Megabytes on this device (S21) — a count about a device, not about a
    /// person, which is the one honest exception to Law 2 and the same
    /// boundary `noRoomOnPhone` states.
    static func megabytes(_ count: Int) -> String { "\(count) MB" }

    /// "Phone" is the concrete noun the voice wants — but on an iPad it is
    /// simply wrong, so the noun follows the device. The one place idiom,
    /// not size class, is the right test. (MainActor because UIDevice is;
    /// every caller is a view.)
    @MainActor static var deviceNoun: String {
        UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "phone"
    }
    @MainActor static var onThisPhone: String { "On this \(deviceNoun)" }
    @MainActor static var keepEverything: String { "Keep everything on this \(deviceNoun)" }
    @MainActor static var voiceNotesPolicy: String { "Voice notes stay on this \(deviceNoun) for the current reading." }

    // MARK: Failure surfaces (S25) — name what happened, name what didn't,
    // offer the one action that helps. No "oops," no "sorry," no error codes.
    static let signInCodeWrong = "That code didn't work. Try again, or send a new one."
    static let cardDeclined = "The card was declined. Nothing changed in your group."
    static func bookNotDownloaded(_ book: String) -> String { "\(book) isn't downloaded yet. It'll finish on Wi-Fi." }
    /// A licensed chapter that would not stream (ledger A45): the page says
    /// so where the words would be, and offers the one thing that helps.
    @MainActor static func chapterWouldntCome(_ book: String) -> String { "\(book) isn't on this \(deviceNoun) yet." }
    static let serverUnreachable = "Can't reach Ribbon right now."
    static let micNeeded = "Ribbon needs the microphone to record a note."
    @MainActor static func noRoomOnPhone(_ megabytes: Int) -> String {
        // A count about a device, not about a person — the boundary of
        // Law 2, stated so nobody over-applies the rule into unusability.
        "There's no room on this \(deviceNoun) for the recording. It needs about \(megabytes) MB."
    }

    // MARK: Notifications (§10.3) — there are six. There will never be a
    // seventh that is about absence.
    static func notifNoteLeft(_ name: String, _ verse: String) -> String { "\(name) left you a note at \(verse)" }
    static func notifNotesLeft(_ name: String) -> String { "\(name) left you a note" }
    static let notifCardsOpen = "The cards are open"
    static func notifReading(_ name: String, _ book: String) -> String { "\(name) is reading \(book)" }
    static func notifThinkingOfYou(_ name: String) -> String { name }
    static func notifFinished(_ book: String) -> String { "You finished \(book) together" }
    /// The title over `notifFinished` — the only notification with one,
    /// because the body is a sentence about the room and the title says
    /// what kind of thing arrived.
    static let aBookFinished = "A book finished"

    // MARK: What's new (A61) — one screen, once per release, on a plain
    // launch. The owner's call against §6.2's "no what's new", so it says
    // the true small thing three times and gets out of the way: no
    // exclamation points, no counts, nothing that sounds like a launch.

    /// What's new (A61): the screen's heading, set in small caps.
    static let whatsNewHeading = "What’s new"
    /// What's new (A61, A65): the line under the heading, in Literata
    /// display — each release's own, found by its id. A release this build
    /// has no line for is headed by the screen's own heading rather than
    /// borrowing another release's words.
    static func whatsNewTitle(_ releaseID: String) -> String {
        switch releaseID {
        case "2027-01-scan": return "Easier to come in"
        case "2026-12-one-page": return "On the same page"
        case "2026-12-new-look": return "Your open book"
        case "2026-10-original": return "The words under the words"
        case "2026-10-following": return "Staying on the same page"
        case "2026-10-flyleaf": return "The front of the book"
        case "2026-10-cards": return "A question of your own"
        case "2026-10-light": return "Light, and the finer points"
        case "2026-10-closing": return "When a room is done"
        case "2026-10-found": return "A door, if you want one"
        case "2026-10-twelve": return "Room for more of you"
        default: return whatsNewHeading
        }
    }
    /// What's new, read again (A65): the day a release came, over its
    /// title — "6 October 2026", day month year, in small caps. Nil for a
    /// day that is not `yyyy-MM-dd`, and then nothing is said. Set by hand
    /// rather than by the phone's locale, so both phones say the same.
    static func whatsNewReleased(_ day: String) -> String? {
        let parts = day.split(separator: "-")
        guard parts.count == 3, parts[0].count == 4,
              let month = Int(parts[1]), (1...12).contains(month),
              let date = Int(parts[2]), (1...31).contains(date)
        else { return nil }
        let months = [
            "January", "February", "March", "April", "May", "June",
            "July", "August", "September", "October", "November", "December",
        ]
        return "\(date) \(months[month - 1]) \(parts[0])"
    }
    /// What's new (A61): the original under the page (A60).
    static let whatsNewOriginalTitle = "The Hebrew and Greek, under every verse"
    /// What's new (A61): how to reach it — the hold you already know, and
    /// the toolbar's verb by the name the toolbar gives it.
    static let whatsNewOriginalBody =
        "Hold a word and its verse lifts, as always — with the word in the original already there. Tap the greek or the hebrew for the rest."
    /// What's new (A61): everybody reads their own version again (A60).
    static let whatsNewOwnVersionTitle = "Your own version again"
    /// What's new (A61): what that means for a mark.
    static let whatsNewOwnVersionBody =
        "Everyone in the room reads the version they choose. A mark lands on the same words in theirs."
    /// What's new (A61): a follow across versions lands on the words (A60).
    static let whatsNewFollowingTitle = "Following lands on the same words"
    /// What's new (A61): what that means when you follow.
    static let whatsNewFollowingBody =
        "Follow someone reading another version and you arrive at the words they are reading, not just the verse."
    /// What's new (A65): following stays with the person you follow (A64).
    static let whatsNewFollowingStaysTitle = "Following stays with them"
    /// What's new (A65, I40): the page on their verse, the screen kept on,
    /// and a follow that is not lost.
    static let whatsNewFollowingStaysBody =
        "Your page goes to the verse they are reading and moves on with them. While you follow, your screen stays on, and a dropped connection or a second phone no longer loses them."
    /// What's new (A65): the phone's own selection (A62).
    static let whatsNewSelectionTitle = "Selecting, the way your phone does"
    /// What's new (A65): how to take a whole verse — the number, or the
    /// toolbar's verb by the name the toolbar gives it.
    static let whatsNewSelectionBody =
        "Hold a word and drag your phone’s own handles. Tap a verse’s number — or the verse, on the toolbar — to take all of it."
    /// What's new (A65): "In this room", for a room of any size (A62).
    static let whatsNewRoomGroupsTitle = "However many of you there are"
    /// What's new (A65): what the section shows now.
    static let whatsNewRoomGroupsBody =
        "In this room shows each different reading once, yours first, with the words that differ brought forward."
    /// What's new (A65): the New King James as it is printed (A64).
    static let whatsNewLordTitle = "The New King James, as printed"
    /// What's new (A65): the divine name, and the copyright line.
    static let whatsNewLordBody =
        "LORD reads LORD where the Hebrew has the divine name, and each chapter carries its copyright line."
    /// What's new (A66): the held word's line, readable over the page.
    static let whatsNewReadableTitle = "The Hebrew, easy to read"
    /// What's new (A66): what changed about it — its own ground, a larger
    /// word, and no verse running through it.
    static let whatsNewReadableBody =
        "The word you hold, in Hebrew or Greek, sits on its own ground above the toolbar, set larger, with no verse running through it."
    /// What's new (A61): the one way on, pinned at the foot. It says where
    /// it goes, because that is all it does.
    static let whatsNewDone = "Open Ribbon"
    /// What's new, read again (A65): the row under This phone in You.
    static let whatsNewRow = "What’s new"
    /// What's new, read again (A65): what the row opens.
    static let whatsNewRowSub = "What each update brought"
    /// What's new, read again (A65): the way back to You, at the foot.
    static let whatsNewHistoryDone = "Done"
    /// What's new (A67): You opens like the front of a Bible.
    static let whatsNewFlyleafTitle = "Your name in the front of the book"
    /// What's new (A67): the flyleaf and its ribbons.
    static let whatsNewFlyleafBody =
        "Tap your face and the page opens the way a Bible does: your name, then a ribbon for each room you read in, left where that room left it."
    /// What's new (A67): your shelf, across your rooms.
    static let whatsNewShelfTitle = "Every book you have finished, on one shelf"
    /// What's new (A67): what is on it.
    static let whatsNewShelfBody =
        "Under your ribbons, an ember for each book you finished in any of your rooms, and who you read it with."
    /// What's new (A67): versions shown in their own words.
    static let whatsNewVersionsTitle = "Choose a version by reading it"
    /// What's new (A67): the specimens, the ribbon, and the page.
    static let whatsNewVersionsBody =
        "Each version shows your verse in its own words, and a ribbon marks the one you read. The size you choose is set on a real page."
    /// What's new (A68): the page, set the way you read it.
    static let whatsNewPageTitle = "The page, the way you read it"
    /// What's new (A68): where it is, and what it does.
    static let whatsNewPageBody =
        "In Text, sliders set the size, the spacing, the weight, the room between letters and the margins, with the page in view while you move them. Each verse can start a line of its own, and the verse numbers can be clearer."
    /// What's new (A69): five typefaces.
    static let whatsNewTypefaceTitle = "Set in the type you read best"
    /// What's new (A69): where it is, and what it does.
    static let whatsNewTypefaceBody =
        "In Text, the page can be set in Literata, Source Serif, EB Garamond, Alegreya or Atkinson Hyperlegible. Each shows your verse in its own letters, at a size that matches."
    /// What's new (A67): the switches say who.
    static let whatsNewNotificationsTitle = "Notifications say who"
    /// What's new (A67): in a room of two.
    static let whatsNewNotificationsBody =
        "In a room of two, the switches use their name, and while a book is open, two of them show what your phone will say, with their face."
    /// What's new (A67): quiet hours as one band.
    static let whatsNewQuietHoursTitle = "Quiet hours, drawn as the night"
    /// What's new (A67): how it is set.
    static let whatsNewQuietHoursBody =
        "One band from noon to noon. Drag either end of the dark stretch. Thinking of you still arrives, as a touch."
    /// What's new (A70): a room holds twelve.
    static let whatsNewTwelveTitle = "A room holds twelve now"
    /// What's new (A70): who can come, and where they sit.
    static let whatsNewTwelveBody =
        "Invite up to twelve people into one room. Past six, the faces round the fire sit in two rows."
    /// What's new (A70): four new inks.
    static let whatsNewInksTitle = "Four new inks"
    /// What's new (A70): which, and why.
    static let whatsNewInksBody =
        "Bronze, jade, sky and iris join the eight, so everyone in a room of twelve has an ink of their own."
    /// What's new (A72): a room that can be found.
    static let whatsNewFindTitle = "Rooms that can be found"
    /// What's new (A72): who decides, and how someone comes in.
    static let whatsNewFindBody =
        "When everyone in a room says yes, people can find it and ask to join. Anyone inside can let them in, and nobody is ever told no."
    /// What's new (A72): you, found.
    static let whatsNewBeingFoundTitle = "Being found, if you choose"
    /// What's new (A72): what is seen, and that it starts off.
    static let whatsNewBeingFoundBody =
        "Turn it on in You, and people can find your name, your face and one line in your own words. It stays off until you do."
    /// What's new (A72): the line under a face in the picture, as someone
    /// would write it.
    static let whatsNewBeingFoundLine = "Reading Mark, slowly."
    /// What's new (A73): a room closed by everyone.
    static let whatsNewClosingTitle = "Closing a room, together"
    /// What's new (A73): how, and what everyone keeps.
    static let whatsNewClosingBody =
        "When everyone in a room says so, or it has been quiet for a month and one of you asks, the room closes. Everyone keeps the whole shelf as a file: every book, note, mark and card."
    /// What's new (A74): the fire's light, and every ember's, falls softly.
    static let whatsNewSoftLightTitle = "The light falls softly"
    /// What's new (A74): what changed about it — it fades the way light
    /// does, with no edge.
    static let whatsNewSoftLightBody =
        "The glow around the fire, and the pool of light under each ember, now fades into the dark the way light does, with no edge around it."
    /// What's new (A74): a finished book's marks, quoted in your version.
    static let whatsNewQuotedMarksTitle = "Your marks, quoted in your version"
    /// What's new (A74): the licensed versions included, and what it says
    /// when a chapter is not here yet.
    static let whatsNewQuotedMarksBody =
        "Open a finished book and each verse you marked is quoted in the version you read, the New King James and the others included. If its chapter isn’t on this phone yet, it says so, and the words come when they can."
    /// What's new (A74): a verse number keeps to its verse.
    static let whatsNewNumbersStayTitle = "A verse number stays with its verse"
    /// What's new (A74): what a full line does now.
    static let whatsNewNumbersStayBody =
        "A number no longer ends a line on its own. When a line is full, it goes down to the next with its verse’s first word."
    /// What's new (A74): a voice note's wave fills its note.
    static let whatsNewWavesFillTitle = "A voice note’s wave, the width of the note"
    /// What's new (A74): however short, and where a drag lands.
    static let whatsNewWavesFillBody =
        "However short a note is, its wave runs the whole width of the note, and a drag along it lands on the bar under your finger."
    /// What's new (A75): the room writes a card.
    static let whatsNewAskTitle = "Ask the room"
    /// What's new (A75): where, how it waits, and that it opens.
    static let whatsNewAskBody =
        "At the end of a chapter, under Ribbon's card, anyone in the room can ask a question of their own. It waits sealed like any card and says whose it is, and the cards open for everyone the moment the last answer is in."
    /// What's new (A75): the question in the picture, as someone would ask it.
    static let whatsNewAskQuestion = "What would you have said to him?"
}

/// The first word of a name, for the places that say it in passing. Kept
/// out of `Copy` because it is not a string: it is the rule for one.
func firstName(_ name: String) -> String {
    let trimmed = name.trimmingCharacters(in: .whitespaces)
    let first = trimmed.split(separator: " ", maxSplits: 1).first.map(String.init) ?? ""
    return first.isEmpty ? name : first
}
