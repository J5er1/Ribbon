import AVFoundation
import SwiftUI
import RibbonCore

// One of the Bible's own words, heard, kept, or given to somebody (A77).

/// Says a word in its own language. The phone's Hebrew and Greek voices are
/// modern ones: near enough to hear a word by, and it is only offered where
/// the phone has one.
@MainActor
final class WordVoice {
    static let shared = WordVoice()
    private let voice = AVSpeechSynthesizer()

    static func canSay(hebrew: Bool) -> Bool {
        AVSpeechSynthesisVoice(language: hebrew ? "he-IL" : "el-GR") != nil
    }

    func say(_ word: GivenWord) {
        voice.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        let said = AVSpeechUtterance(string: word.text)
        said.voice = AVSpeechSynthesisVoice(language: word.isHebrew ? "he-IL" : "el-GR")
        said.rate = AVSpeechUtteranceDefaultSpeechRate * 0.8
        voice.speak(said)
    }
}

/// What can be done with an opened word: hear it, keep it, give it.
struct WordActions: View {
    @Environment(AppModel.self) private var model
    let room: Room
    let word: GivenWord
    let verse: VerseAddress
    var onBack: () -> Void
    @State private var giving = false

    var body: some View {
        let mine = model.exchanges(in: room).last {
            $0.kind == .word && $0.personID == model.me?.id && $0.verse == verse
                && $0.word?.text == word.text && $0.body == nil && $0.toID == nil
        }
        HStack(spacing: 8) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Palette.text)
                    .frame(width: 56, height: 72)
                    .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(Copy.back)
            if WordVoice.canSay(hebrew: word.isHebrew) {
                button(Copy.hearIt, "speaker.wave.2") { WordVoice.shared.say(word) }
            }
            if model.mayExchange(in: room) {
                button(mine == nil ? Copy.keepWord : Copy.keptWord, "bookmark", on: mine != nil) {
                    if let mine { model.takeBack(mine) }
                    else { _ = model.say(.word, in: room, reading: reading, verse: verse, word: word) }
                }
                if !model.others(in: room).isEmpty {
                    button(Copy.giveWord, "heart") { giving = true }
                }
            }
        }
        .sheet(isPresented: $giving) {
            GiveWordSheet(room: room, reading: reading, word: word, verse: verse)
        }
    }

    private var reading: Reading? {
        model.state.readings.last { $0.roomID == room.id && $0.bookID == verse.bookID }
    }

    private func button(_ title: String, _ symbol: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 18, weight: .medium)).frame(height: 24)
                Text(title).font(RibbonType.uiMedium(16)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(on ? BookCloth.ink : Palette.text)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(
                on ? Palette.text : PageInk.field,
                in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .animation(RibbonMotion.touched, value: on)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}

/// A word, given: the word on a cloth in your colour, and a line in your
/// own voice.
struct GiveWordSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room
    var reading: Reading?
    let word: GivenWord
    let verse: VerseAddress
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        let others = model.others(in: room)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Copy.giveThisTo(others))
                        .font(RibbonType.displayMedium(28))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 40)
                    WordSpecimen(word: word)
                        .padding(.top, 16)
                    Text(verse.formatted)
                        .font(RibbonType.uiMedium(16))
                        .padding(.top, 8)
                        .padding(.bottom, 8)
                }
                .foregroundStyle(BookCloth.ink)
                .padding(.horizontal, PageInk.margin)
                .cloth((model.me.map { model.ribbonInk(of: $0.id, in: room) } ?? .indigo).color)
                VStack(alignment: .leading, spacing: 16) {
                    SayingBox(text: $text, prompt: Copy.sayItYourWay(others), focus: $focused)
                    Bookplate(title: Copy.leaveItForThem) {
                        // To one other it is given by name; to a group it is
                        // everybody's, and says something even unsaid.
                        let people = model.members(of: room).filter { $0.personID != model.me?.id }
                        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        model.say(
                            .word, in: room, reading: reading,
                            to: people.count == 1 ? people[0].personID : nil, verse: verse,
                            body: said.isEmpty && people.count > 1 ? word.translit : said, word: word)
                        dismiss()
                    }
                }
                .padding(.horizontal, PageInk.margin)
                .padding(.vertical, 20)
            }
        }
        .exchangeSheet([.large])
    }
}
