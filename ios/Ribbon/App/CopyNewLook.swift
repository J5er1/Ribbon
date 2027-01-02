import Foundation
import RibbonCore

// The new look's words (I48), in the order a person meets them. Kept apart
// from `Copy.swift` while the new look is on the iPhone alone: when Android
// takes it, this is the list to carry across.

extension Copy {
    // MARK: The four places

    static let home = "Home"
    static let books = "Books"
    static let saved = "Saved"
    static let together = "Together"
    static let settings = "Settings"

    // MARK: Home

    static let yourReading = "Your reading"
    static func youAnd(_ others: [String]) -> String {
        others.count > 3 ? "You, \(others[0]), \(others[1]) and others" : listOf([you] + others)
    }
    static func listOf(_ names: [String]) -> String {
        guard let last = names.last else { return "" }
        return names.count == 1 ? last : names.dropLast().joined(separator: ", ") + " and " + last
    }
    static let changeWhoYoureReadingWith = "Change who you're reading with"
    static func isReadingNow(_ name: String) -> String { "\(name) is reading now" }
    static func isReadingNow(_ name: String, _ place: String) -> String { "\(name) is reading \(place) now" }
    static func isAt(_ name: String, _ place: String) -> String { "\(name) is at \(place)" }
    static func areAt(_ names: [String], _ place: String) -> String { "\(listOf(names)) are at \(place)" }
    static func readWithNow(_ name: String) -> String { "Read with \(name) now" }
    static let keepReading = "Keep reading"
    /// Two people on one page (A82).
    static func withThem(_ name: String) -> String { "With \(name)" }
    static func isAway(_ name: String) -> String { "\(name) is away" }
    static let readOnMyOwn = "Read on my own"
    static func startBook(_ book: String) -> String { "Start \(book)" }
    static func orOpenMyPlace(_ place: String) -> String { "Or open my place, \(place)" }
    static func orOpenTheRibbon(_ who: String?, _ place: String) -> String {
        who.map { "Or go to \($0)'s ribbon, \(place)" } ?? "Or go to your ribbon, \(place)"
    }
    static func fireTitle(_ state: FireState) -> String {
        switch state {
        case .catching: return "Your fire is catching"
        case .burning: return "Your fire is burning"
        case .steady: return "Your fire is steady"
        case .banked: return "Your fire is resting"
        }
    }
    static func fireDetail(_ state: FireState, people: Int) -> String {
        switch state {
        case .catching: return "It grows as you read"
        case .burning:
            return people > 2 ? "It's brightest when everyone reads"
                : people == 2 ? "It's brightest when you both read" : "It's kept by reading"
        case .steady: return people > 2 ? "You've been reading together" : "You've both been reading"
        case .banked: return "Today is a quiet day. It will keep"
        }
    }
    static func leftNotes(_ names: [String], voice: Bool, several: Bool) -> String {
        "\(listOf(names)) left you " + (several ? "notes" : voice ? "a voice note" : "a note")
    }
    static let answersAreIn = "Everyone has answered"
    static func openTheCard(_ place: String) -> String { "See what they said, \(place)" }
    static let inviteToRead = "Ask someone to read with you"
    static let inviteToReadDetail = "They get a link, and a ribbon of their own"
    static let inviteIsOut = "Your invite hasn't been opened yet"
    static let sendItAgainDetail = "Send it again"
    static let whatWillYouRead = "What will you read first?"
    static let whatWillYouReadBody = "Start anywhere. Every book keeps your place."
    static let chooseABook = "Choose a book"
    static let ifYoureNotSure = "If you're not sure"
    static let whyStart: [String: String] = [
        "RUT": "Loyal love in a hard season", "MRK": "The life of Jesus, told fast",
        "JHN": "Who Jesus says he is", "PHP": "A warm letter from prison",
        "PSA": "Prayers for every kind of day",
    ]

    // MARK: The fire

    static let theFire = "The fire"
    static let fireExplained = "It burns while you read, and brighter when you read together. It never goes out, and it never says who hasn't read."

    // MARK: Books

    static let searchBooks = "Try Ruth 2:12, or ps 23"
    static let clearTheSearch = "Clear the search"
    static let youreReading = "You're reading"
    static let booksFootnote = "A book takes its colour when you open it. An ember means you finished it."
    static let alsoOpen = "Also open"
    static func openAt(_ place: String) -> String { "Open \(place)" }
    static func readBook(_ book: String) -> String { "Read \(book)" }
    static let readAgain = "Read it again"
    static func keepsYourPlace(_ book: String) -> String { "\(book) keeps your place." }
    static func bookSpoken(_ book: String, reading: Bool, finished: Bool) -> String {
        book + (reading ? ", reading now" : finished ? ", finished" : "")
    }
    static func chapterSpoken(_ chapter: Int) -> String { "Chapter \(chapter)" }
    static let chooseAChapter = "Choose a chapter"

    // MARK: Saved

    static let searchSaved = "A word, a verse, or what they said"
    static let all = "All"
    static let marks = "Highlights"
    static let notesTitle = "Notes"
    static let showAnother = "Show another"
    static func markedThis(_ name: String?) -> String { name.map { "\($0) marked this" } ?? "You marked this" }
    static func wrote(_ name: String?) -> String { name.map { "\($0) wrote" } ?? "You wrote" }
    static let waitsAtTheVerse = "A note is waiting for you at this verse"
    static func onlyThis(_ ink: String) -> String { "Only \(ink)" }
    static let voiceNote = "A voice note"
    static let nothingInThis = "Nothing here yet."

    // MARK: Together

    static func tellThinking(_ name: String) -> String { "Tell \(name) you're thinking of them" }
    static let holdToSend = "Press and hold"
    static func toldThinking(_ name: String) -> String { "\(name) will feel it" }
    static func notStarted(_ book: String) -> String { "Hasn't opened \(book) yet" }
    static let youStart = "Not started yet"
    static let betweenYourBooks = "Between books"
    static let finishedTogetherTitle = "Finished together"
    static let finishedTitle = "Finished"
    static let nothingFinished = "When you finish a book, its ember is kept here."
    static let seeThemAll = "See them all"
    static let aboutThisRoom = "About this group"
    static let aboutThisRoomDetail = "Its name, your colour, and leaving"
    static let someoneAsked = "Someone has asked to join"
    static let inviteAnother = "Invite someone"
    static let onYourOwn = "Reading is better with someone"
    static let onYourOwnBody = "Send one person a link. You'll see each other's places, highlights and notes."

    // MARK: Who you're reading with

    static let readingWith = "Reading with"
    static let readWithSomeoneElse = "Read with someone else"
    static let readWithSomeoneElseDetail = "Each group keeps its own books"
    static let iHaveAnInvite = "I have an invite"
    static let nothingOpen = "No book open"

    // MARK: Settings

    static let yourRibbon = "Your ribbon"
    static let groupIsFull = "This group is full"
    static let theBibleItself = "the Bible"
    static func readingNow(_ book: String) -> String { "Reading \(book)" }
    static let whatItCosts = "What Ribbon costs"
    static let moreGroups = "Other groups"
    static let nameYourGroup = "What do you call yourselves?"
    static let nameYourGroupDetail = "You can leave it empty and Ribbon uses your names."
    static let spacingAndVerses = "Spacing and verses"
    static let whatYoureTold = "What you're told"
    static let whatYoureToldDetail = "Notes, answers, reading"
    static let quietHoursOff = "Off"
    static func quietFrom(_ from: String, _ to: String) -> String { "\(from) to \(to)" }
    static let howToUse = "How to use Ribbon"
    static let downloadsTitle = "Bibles on this phone"
    static let yourRibbonLede = "It keeps your place, and it's how others know you."
    static let versionOf = "Version"
    static func pageDetail(_ face: String, _ version: String) -> String { "\(face), \(version)" }
    static let yourColourIn = "Your colour"
    static func takenBy(_ name: String) -> String { "\(name) has this one" }

    // MARK: Coming in

    static let theApp = "The Read Together\nBible app"
    static let theAppDetail = "With one person, with a group, or on your own."
    static let getStartedNow = "Get started"
    static let iHaveAnAccount = "I already have an account"
    static let firstYourRibbon = "First, your ribbon"
    static let firstYourRibbonBody = "It keeps your place, and it's how others know you."
    static let next = "Continue"
    static let whoWith = "Who are you\nreading with?"
    static let withOne = "One person"
    static let withOneBody = "Your spouse, a friend, a parent. You always see where the other one is."
    static let withOneButton = "Read with one person"
    static let withGroup = "A small group"
    static let withGroupBody = "Up to twelve of you in one Bible, each with a ribbon of your own."
    static let withGroupButton = "Read with a small group"
    static let withYouth = "A youth group"
    static let withYouthBody = "One link for everyone, and you let each person in. You all see each other's highlights and notes."
    static let withYouthButton = "Read with a youth group"
    static let withNobody = "On my own"
    static let withNobodyBody = "Your own place and your own notes. You can ask someone in any time."
    static let withNobodyButton = "Read on my own"
    static let andWho = "And who's\nreading with you?"
    static let andWhoBody = "Two ribbons, one Bible. You'll always see where you both are."
    static let theirName = "Their name"
    static let nameTheGroup = "What do you\ncall yourselves?"
    static let nameTheGroupBody = "It's what everyone sees when they join. You can change it later."
    static let groupName = "Tuesday group"
    static let whereToBegin = "Where would\nyou like to begin?"
    static let anyPassage = "Any book, chapter or verse"
    static let change = "Change"
    static func readPlace(_ place: String) -> String { "Read \(place)" }
    static func sendOther(_ name: String?) -> String { "Send \(name ?? "them")\nthe other ribbon" }
    static let sendGroup = "Send everyone\ntheir ribbon"
    static func inviteMessage(_ me: String, _ book: String) -> String { "\(me) wants to read \(book) with you on Ribbon." }
    static func dontWait(_ name: String?) -> String {
        "You don't have to wait. Anything you mark will be there when \(name ?? "they") arrive\(name == nil ? "" : "s")."
    }
    static let doThisLater = "Do this later"
    static let tryIt = "One thing to try"
    static let tryHold = "Hold this verse"
    static let tryColour = "Now pick a colour"
    static let tryDone = "That's kept"
    static let tryDoneBody = "Anyone reading with you sees it land. Hold any verse to mark it, leave a note, or see the Hebrew or Greek under it."
    static let openMyBible = "Open my Bible"
    static let addAFace = "Add a photo"

    // MARK: Shown round, for people who already use Ribbon

    static func roundHello(_ name: String?) -> String { name.map { "\($0), Ribbon has\na new look" } ?? "Ribbon has\na new look" }
    static let roundHelloBody = "Everything you've read, marked and written is still here. A few things have moved."
    static let roundStart = "Show me what moved"
    static let roundSkip = "Go straight to my book"
    static let roundRibbon = "You have\na ribbon now"
    static let roundRibbonBody = "It hangs in your book and keeps your place. Pick the colour you'd like to be."
    static let roundRibbonKept = "This is yours"
    static let roundHome = "Home is\nyour open book"
    static let roundHomeBody = "Tap the button, or your ribbon, and you're reading. The fire is just under it."
    static let roundPlaces = "Everything else\nhas a place"
    static let roundBooks = "All sixty-six, on a shelf. The ones you've finished keep their ember."
    static let roundSaved = "Every highlight and note, yours and theirs."
    static let roundTogether = "The people you read with, and what you've finished."
    static let roundSettings = "Settings are the round button, top right."
    static let roundEnd = "That's all\nthat moved"
    static let roundEndBody = "You can see this again in Settings, under How to use Ribbon."
    static let done = "Done"

    // MARK: What's new (A77)

    static let whatsNewNewLookTitle = "A new look, and your ribbon in it"
    static let whatsNewNewLookBody =
        "Home is your open book, in the book's own colour, with your ribbon hanging in it. Tap the button, or pull the ribbon, and you're reading."
    static let whatsNewSaidBackTitle = "Say something back"
    static let whatsNewSaidBackBody =
        "Tap a highlight or a note. Say me too, reply, or put it on your list to talk about later."
    static let whatsNewCatchUpTitle = "Catch up, one thing at a time"
    static let whatsNewCatchUpBody =
        "When the others have been reading, Home has what they left for you. Go through it before you open the book."
    static let whatsNewReadTonightTitle = "Read tonight, and pray for each other"
    static let whatsNewReadTonightBody =
        "Pick a time and ask. Your phone reminds you both. Under Together there's room for something to pray about."
    static let whatsNewListenTogetherTitle = "Listen together"
    static let whatsNewListenTogetherBody =
        "Tap the speaker while you read. Anyone else in the book can listen along, each in their own version."
    static let whatsNewMarksLiveTitle = "See each other's marks as they're made"
    static let whatsNewMarksLiveBody =
        "When you're both in the book, a highlight or a note one of you makes appears on the other's page, without opening it again."
    static let whatsNewScanTitle = "Scan to join"
    static let whatsNewScanBody =
        "An invite now has a code under it. Someone beside you can point their camera at it, and whatever they have open, Ribbon asks if they want to join."
    static let whatsNewSigningOutTitle = "Signed out is out"
    static let whatsNewSigningOutBody =
        "Signing out now takes your name, your group and your notes off this phone. They are all there when you sign back in."
    static let whatsNewOnePageTitle = "One page between you"
    static let whatsNewOnePageBody =
        "Read with someone and your pages stay together. Scroll on either phone and both move, live, to the same verse. Tap “Read on my own” whenever you like."
    static let whatsNewTheirPageTitle = "A page for each of you"
    static let whatsNewTheirPageBody =
        "Tap someone under Together. Their ribbon hangs in your open book, with everything they've left for you under it. Hold to tell them you're thinking of them, in a group of any size."
    static let whatsNewTakeTurnsTitle = "Take turns reading"
    static let whatsNewTakeTurnsBody =
        "Split a chapter between you, or change over every passage, verse or chapter. The page shows whose turn it is."
    static let whatsNewGivenWordTitle = "Give a word"
    static let whatsNewGivenWordBody =
        "Open the Hebrew or Greek under a verse, tap a word to hear it, keep it, or give it to someone with a line of your own."
    static let whatsNewLaidRibbonTitle = "Lay your ribbon where you like"
    static let whatsNewLaidRibbonBody =
        "Hold a verse and lay your ribbon there. It stays until you lift it."
    static let whatsNewKeepsakeTitle = "A page for every finished book"
    static let whatsNewKeepsakeBody =
        "Its colour, both your ribbons, what you marked and what you said, and a picture of it to keep."

    // The Hebrew, on its own page.
    static let tapAWord = "Tap a word to see what it means"
    static let sameWordAlso = "The same word, also here"
    static let wordGrammar = "Grammar"

    // Saved, before there is anything in it.
    static let firstLineMarked = "The first line"
    static let firstLineRest = " you highlight will be here."
    static let firstLineBody = "So will every note, and every Hebrew word you keep."
    static let howToHighlight = "Hold a verse to highlight it"
    static let howToHebrew = "Tap Hebrew to look inside it"
    static let howToNote = "Leave a note beside it"

    // A quiet day, on the fire's own page.
    static let quietDayHoldIt = "Hold to rest the fire for today."
    static let quietDayRests = "The fire rests until tomorrow."
}


