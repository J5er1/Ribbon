import SwiftUI
import RibbonCore

// A note, open (S04) — inline in the text, never a sheet. The single most
// important emotional moment in the app: reading what someone left.

struct NoteCard: View {
    @Environment(AppModel.self) private var model
    let note: Note
    /// The reader's view of the author.
    let author: Person?
    let authorInk: Ink
    var onTakeBack: () -> Void
    var onEdit: () -> Void
    /// The way to answer it (A77). Nil where there is nobody to.
    var onAnswer: (() -> Void)?

    @State private var player = VoicePlayer()
    @State private var transcriptShown = false
    @State private var audioURL: URL?

    private var isMine: Bool { note.authorID == model.me?.id }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                PortraitView(
                    person: author, ink: authorInk, size: 22,
                    image: author.flatMap { model.portrait($0.id) })
                SmallCaps(RibbonClock.phrase(for: note.createdAt), size: 12)
                Spacer()
            }

            switch note.kind {
            case .written:
                Text(note.body ?? "")
                    .font(RibbonType.ui(18))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            case .voice:
                voiceBody
            }
            if let onAnswer {
                let said = model.state.exchanges.contains { $0.about == note.id && $0.kind == .reply }
                Button(action: onAnswer) {
                    Text(said ? Copy.seeReplies : Copy.replyTile)
                        .font(RibbonType.uiMedium(16))
                        .foregroundStyle(Palette.text)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
            }
            // The verse in the author's own version used to be quoted
            // here, and went with A42, when a room read one version and
            // their words were the words on this page. Everybody reads
            // their own again (A60), so it could come back; it has not yet.
        }
        .padding(.vertical, 8)
        .contextMenu {
            if isMine {
                Button(Copy.edit, action: onEdit)
                Button(Copy.takeBack, role: .destructive, action: onTakeBack)
            }
        }
        .task {
            if let path = note.audioPath {
                audioURL = await model.store.audioFileURL(path)
            }
        }
        .onDisappear { player.stop() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var voiceBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            WaveformView(
                peaks: note.waveform ?? [],
                ink: authorInk,
                progress: player.progress,
                onScrub: { player.scrub(to: $0) },
                onTap: togglePlayback)

            switch note.transcriptState {
            case .pending:
                SmallCaps(Copy.transcriptComing, size: 12)
            case .failed:
                HStack(spacing: 10) {
                    Text(Copy.noTranscript)
                        .font(RibbonType.ui(14))
                        .foregroundStyle(Palette.muted)
                    Button { model.retryTranscript(note) } label: {
                        Text(Copy.tryAgain)
                            .font(RibbonType.ui(14))
                            .foregroundStyle(Palette.text)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle().inset(by: -8))
                    }
                    .buttonStyle(.plain)
                }
            case .ready, nil:
                if let transcript = note.transcript {
                    Button {
                        withAnimation(RibbonMotion.settle) { transcriptShown.toggle() }
                    } label: {
                        if transcriptShown {
                            Text(transcript)
                                .font(RibbonType.ui(14))
                                .foregroundStyle(Palette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                        } else {
                            SmallCaps(Copy.transcript, size: 12)
                                .frame(minHeight: 44)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(transcriptShown ? Copy.hidesTheTranscript : Copy.showsTheTranscript)
                }
            }
        }
    }

    private func togglePlayback() {
        if player.isPlaying {
            player.pause()
        } else if player.progress > 0, player.progress < 1 {
            player.resume()
        } else if let audioURL {
            player.play(url: audioURL)
        }
    }

    private var accessibilityText: String {
        let name = author?.name ?? Copy.someone
        switch note.kind {
        case .written:
            return Copy.noteFrom(name, note.body ?? "")
        case .voice:
            return Copy.voiceNoteFrom(name, note.transcript ?? "")
        }
    }
}

/// The waveform, drawn in the author's ink, filling left-to-right as it
/// plays. No timer, no duration readout — a duration is a count and it
/// makes people self-conscious about how long they talked.
///
/// Across the whole of the note, whatever the number of peaks (A74): each
/// has an equal share of the width and its bar stands in the middle of it.
/// The bars were a fixed step from the leading edge, so a short note — or
/// the tour's forty — filled part of the card and stopped, and the width
/// drawn said how long somebody talked, which is a duration by another
/// name. It also put the bars somewhere a drag did not: a scrub reads the
/// whole width, so on a short note the finger was past the last bar long
/// before the note's end. Now the share a finger is in is the bar it is on.
struct WaveformView: View {
    var peaks: [Float]
    var ink: Ink
    var progress: Double
    var onScrub: (Double) -> Void
    var onTap: () -> Void

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            HStack(alignment: .center, spacing: 0) {
                let bars = displayPeaks
                ForEach(bars.indices, id: \.self) { index in
                    let played = Double(index) / Double(max(1, bars.count)) <= progress
                    Capsule()
                        .fill(ink.color.opacity(played ? 1 : 0.35))
                        .frame(width: 2, height: max(3, CGFloat(bars[index]) * 30))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        onScrub(max(0, min(1, value.location.x / max(1, width))))
                    })
        }
        .frame(height: 44)
        .accessibilityLabel(Copy.playTheVoiceNote)
        .accessibilityAddTraits(.isButton)
    }

    private var displayPeaks: [Float] {
        peaks.isEmpty ? Array(repeating: 0.2, count: 40) : peaks
    }
}
