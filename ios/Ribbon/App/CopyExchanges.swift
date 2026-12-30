import Foundation
import RibbonCore

// The words for what passes between people over the page (A77). They ask
// nothing twice, count nothing, and never say who has not answered.

extension Copy {
    // MARK: On a mark or a note

    static func markedByLine(_ name: String?) -> String { name.map { "\($0) highlighted this" } ?? "You highlighted this" }
    static func wroteByLine(_ name: String?) -> String { name.map { "\($0) left this note" } ?? "You left this note" }
    static let meToo = "Me too"
    static func saidMeToo(_ names: [String]) -> String { "\(listOf(names)) said me too" }
    static let talkLater = "Talk later"
    static let onYourList = "On your list"
    static func replyPrompt(_ name: String?) -> String { name.map { "Reply to \($0)" } ?? "Add something" }
    static let sendReply = "Send reply"
    static let replyTile = "Reply"
    static let seeReplies = "See replies"
    static let removeHighlight = "Remove this highlight"
    static let removeNote = "Take back this note"
    static let takeBackReply = "Take back"
    static func originalTile(greek: Bool) -> String { greek ? "Greek" : "Hebrew" }

    // MARK: Catch up

    static func catchUpWith(_ names: [String]) -> String { "Catch up with \(listOf(names))" }
    static let catchUpDetail = "What's been left for you"
    static func leftYouANote(_ name: String) -> String { "\(name) left you a note" }
    static func leftYouAVoiceNote(_ name: String) -> String { "\(name) left you a voice note" }
    static func highlightedThis(_ name: String) -> String { "\(name) highlighted this" }
    static func saidBack(_ name: String) -> String { "\(name) said something back" }
    static func gaveYouAWord(_ name: String) -> String { "\(name) gave you this word" }
    static func askedYouToPray(_ name: String) -> String { "\(name) asked you to pray" }
    static let nextOne = "Next"
    static let openItInTheBook = "Open it in the book"
    static let closeCatchUp = "Close"

    // MARK: Tonight

    static let readTogetherQuestion = "Read together tonight?"
    static let readTogetherDetail = "Pick a time and ask"
    static let pickATime = "What time suits you?"
    static func askThem(_ names: [String]) -> String { names.count > 3 ? "Ask everyone" : "Ask \(listOf(names))" }
    static func eveningWhen(_ date: Date) -> String {
        let hour = date.formatted(date: .omitted, time: .shortened)
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return calendar.component(.hour, from: date) >= 17 ? "Tonight at \(hour)" : "Today at \(hour)"
        }
        return "Tomorrow at \(hour)"
    }
    static func youAsked(_ names: [String]) -> String { names.count > 3 ? "You asked everyone" : "You asked \(listOf(names))" }
    static func asksToRead(_ name: String) -> String { "\(name) asks if you'll read together" }
    static let yesIllBeThere = "Yes, I'll be there"
    static let notTonight = "Not tonight"
    static func notTold(_ name: String) -> String { "\(name) isn't told if you say not tonight." }
    static func readingWithThem(_ names: [String]) -> String { "Reading with \(listOf(names))" }
    static let youllBeReminded = "Your phone will remind you when it's time."
    static let changeYourMind = "You said not tonight. Tap to change your mind"
    static let iCantMakeIt = "I can't make it"
    static func eveningReminder(_ names: [String]) -> String {
        names.isEmpty ? "It's time to read" : "It's time to read with \(listOf(names))"
    }
    static let readingTonight = "Reading tonight"
    static let readingTonightSub = "When somebody asks, or says yes"

    // MARK: Prayer

    static let prayingTitle = "Praying for each other"
    static func whatCanTheyPray(_ names: [String]) -> String {
        names.isEmpty ? "What would you like to pray for?"
            : names.count > 3 ? "What can everyone pray for?" : "What can \(listOf(names)) pray for?"
    }
    static let oneLineIsPlenty = "One line is plenty"
    static func shareWith(_ names: [String]) -> String {
        names.isEmpty ? "Keep it here" : names.count > 3 ? "Share with everyone" : "Share with \(listOf(names))"
    }
    static let askForPrayer = "Ask for prayer"
    static let askForPrayerDetail = "Something to carry together"
    static let iPrayed = "I've prayed"
    static let youPrayed = "You've prayed"
    static func havePrayed(_ names: [String]) -> String { names.count == 1 ? "\(names[0]) has prayed" : "\(listOf(names)) have prayed" }

    // MARK: Words

    static let words = "Words"
    static let toTalkAbout = "To talk about"
    static let noWordsKept = "Hold a verse, open its Hebrew or Greek, and keep a word you want to remember."
    static let nothingToTalkAbout = "Tap a highlight or a note and choose Talk later. It waits here until you do."
    static let weTalked = "We talked about it"
    static let hearIt = "Hear"
    static let keepWord = "Save"
    static let keptWord = "Saved"
    static let giveWord = "Give"
    static func giveThisTo(_ names: [String]) -> String { names.count > 3 ? "Give this to everyone" : "Give this to \(listOf(names))" }
    static func sayItYourWay(_ names: [String]) -> String {
        names.count == 1 ? "Say it the way you'd say it to \(names[0])" : "Say it the way you'd say it out loud"
    }
    static let leaveItForThem = "Leave it for them"
    static func givenBy(_ name: String?) -> String { name.map { "From \($0)" } ?? "You gave this" }

    // MARK: Listening

    static let listen = "Listen"
    static let listening = "Listening"
    static func listeningWith(_ names: [String]) -> String { "Listening with \(listOf(names))" }
    static func isListening(_ name: String) -> String { "\(name) is listening" }
    static func listenAlong(_ name: String) -> String { "Listen with \(name)" }
    static let stopListening = "Stop"
    static let pauseListening = "Pause"
    static let carryOnListening = "Carry on"

    // MARK: Taking turns (A80)

    static let readAloud = "Read aloud"
    static let listenToIt = "Listen"
    static let takeTurns = "Take turns reading"
    static func howToShare(_ heading: String) -> String { "How will you share \(heading)?" }
    static func turnSplit(_ split: TurnSplit) -> String {
        switch split {
        case .part: "Split the chapter"
        case .passage: "A passage each"
        case .verse: "A verse each"
        case .chapter: "A chapter each"
        }
    }
    /// "You read 1 to 11, Maya 12 to 23".
    static func shared(_ parts: [(name: String?, verses: ClosedRange<Int>)]) -> String {
        parts.enumerated().map { index, part in
            let verses = part.verses.count == 1 ? "\(part.verses.lowerBound)" : "\(part.verses.lowerBound) to \(part.verses.upperBound)"
            guard index == 0 else { return "\(part.name ?? "you") \(verses)" }
            return part.name.map { "\($0) reads \(verses)" } ?? "You read \(verses)"
        }
        .joined(separator: ", ")
    }
    static func partEach(_ parts: Int) -> String { "\(parts) parts, about as long as each other" }
    static func passageEach(_ passages: Int) -> String {
        "\(passages) passages, changing over where the text pauses"
    }
    static let verseEach = "Changing over at every verse"
    static func reads(_ name: String?, _ heading: String) -> String {
        name.map { "\($0) reads \(heading)" } ?? "You read \(heading)"
    }
    static func thenReads(_ name: String?, _ heading: String) -> String {
        name.map { "\($0) reads \(heading)" } ?? "you read \(heading)"
    }
    static let whosReading = "Who's reading"
    static let whoReadsFirst = "Who reads first"
    static let startReading = "Start reading"
    static let yourTurn = "Your turn"
    static func isReadingAloud(_ name: String) -> String { "\(name) is reading" }
    static func turnVerses(_ verses: ClosedRange<Int>) -> String {
        verses.count == 1 ? "Verse \(verses.lowerBound)" : "Verses \(verses.lowerBound) to \(verses.upperBound)"
    }
    static func passTo(_ name: String) -> String { "Pass to \(name)" }
    static let passShort = "Pass"
    static let myTurn = "My turn"
    static let finishTurns = "Finish"
    static let chapterRead = "Read together"
    static func readChapter(_ heading: String) -> String { "Read \(heading)" }
    static let nextShort = "Next"
    static let stopTurns = "Stop taking turns"
    static func takeTurnsWith(_ name: String) -> String { "Take turns with \(name)" }

    // MARK: The ribbon, laid

    static func layRibbon(_ verse: Int) -> String { "Lay my ribbon at verse \(verse)" }
    static let wholeVerse = "Whole verse"
    static let layRibbonShort = "Lay ribbon here"
    static let liftRibbon = "Lift my ribbon"
    static let undo = "Undo"
    static let noteVerb = "Note"
    static let speakVerb = "Speak"

    // MARK: The keepsake

    static func readTogetherBy(_ names: [String]) -> String {
        names.count > 5 ? "Read together by \(names.prefix(4).joined(separator: ", ")) and others"
            : names.count > 1 ? "Read together by \(listOf(names))" : "Read by \(names.first ?? you)"
    }
    static let emberKept = "Its fire is kept with your finished books"
    static let saveAsPicture = "Save as a picture"
    static let whatYouMarked = "What you marked"
    static let whatYouSaid = "What you said"
}
