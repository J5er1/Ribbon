import AVFoundation
import SwiftUI
import RibbonCore

// Listening together (A77). Each phone reads aloud for itself, in its own
// version; what travels between them is only which verse whoever started it
// has come to. So nothing is streamed, two people on two versions stay in
// the same verse, and a lost message costs a verse and not the evening.

@MainActor
@Observable
final class Listener: NSObject {
    /// The verse being read. Nil when nothing is.
    private(set) var place: VerseAddress?
    private(set) var paused = false
    /// Who you are listening along with; nil when it is you who started.
    private(set) var with: UUID?

    /// A verse's words as this page has them, and the verse after one.
    @ObservationIgnored var words: (VerseAddress) -> String? = { _ in nil }
    @ObservationIgnored var after: (VerseAddress) -> VerseAddress? = { _ in nil }
    /// Where it has come to, for the others: nil for stopped or paused.
    @ObservationIgnored var tell: (VerseAddress?) -> Void = { _ in }

    /// Made when it is first needed: the page is rebuilt while it moves.
    @ObservationIgnored private lazy var voice: AVSpeechSynthesizer = {
        let voice = AVSpeechSynthesizer()
        voice.delegate = self
        return voice
    }()
    @ObservationIgnored private var saying: ObjectIdentifier?
    /// The verse they have gone on to while this phone is still in the last.
    @ObservationIgnored private var next: VerseAddress?

    func start(at address: VerseAddress, with person: UUID? = nil) {
        with = person
        paused = false
        next = nil
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        say(address)
    }

    /// Whoever you are listening with has come to a verse.
    func theyAreAt(_ address: VerseAddress) {
        guard with != nil, !paused, let place, address != place else { return }
        // One ahead: this verse is finished first. Further, or back: there.
        if after(place) == address, voice.isSpeaking { next = address } else { say(address) }
    }

    func toggle() {
        guard let place else { return }
        paused.toggle()
        if paused {
            voice.pauseSpeaking(at: .word)
            if with == nil { tell(nil) }
        } else {
            if !voice.continueSpeaking() { say(place) }
            if with == nil { tell(place) }
        }
    }

    func stop() {
        guard place != nil else { return }
        saying = nil
        voice.stopSpeaking(at: .immediate)
        if with == nil { tell(nil) }
        place = nil
        with = nil
        next = nil
        paused = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func say(_ address: VerseAddress) {
        guard let text = words(address) else { return stop() }
        saying = nil
        voice.stopSpeaking(at: .immediate)
        let said = AVSpeechUtterance(string: text)
        said.voice = Self.best
        said.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        said.postUtteranceDelay = 0.25
        saying = ObjectIdentifier(said)
        place = address
        voice.speak(said)
        if with == nil { tell(address) }
    }

    fileprivate func finished(_ one: ObjectIdentifier) {
        guard one == saying, let place else { return }
        saying = nil
        if with != nil {
            // Theirs to turn: this phone waits in the verse until they do.
            if let next {
                self.next = nil
                say(next)
            }
        } else if let next = after(place) {
            say(next)
        } else {
            stop()
        }
    }

    /// The best English voice this phone has been given.
    private static let best: AVSpeechSynthesisVoice? = {
        let own = AVSpeechSynthesisVoice.currentLanguageCode()
        let language = own.hasPrefix("en") ? own : "en-GB"
        let voices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language == language && !$0.voiceTraits.contains(.isNoveltyVoice)
        }
        return voices.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: language)
    }()
}

extension Listener: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let one = ObjectIdentifier(utterance)
        Task { @MainActor in self.finished(one) }
    }
}

/// The foot of the page while it is being read to you.
struct ListeningBar: View {
    @Environment(AppModel.self) private var model
    let listener: Listener
    var alongside: [String]

    var body: some View {
        HStack(spacing: 14) {
            Button { listener.toggle() } label: {
                Image(systemName: listener.paused ? "play.fill" : "pause.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(BookCloth.ink)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Palette.chartreuse))
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(listener.paused ? Copy.carryOnListening : Copy.pauseListening)
            VStack(alignment: .leading, spacing: 0) {
                Text(alongside.isEmpty ? Copy.listening : Copy.listeningWith(alongside))
                    .font(RibbonType.uiMedium(17))
                    .foregroundStyle(Palette.text)
                Text(listener.place?.formatted ?? "")
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            Button { listener.stop() } label: {
                Text(Copy.stopListening)
                    .font(RibbonType.uiMedium(17))
                    .foregroundStyle(Palette.text)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
        }
        .padding(8)
        .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.group, style: .continuous))
        .padding(.horizontal, 16)
        .readableColumn()
    }
}
