import SwiftUI
import RibbonCore

// Leaving a note (S05): the toolbar rises from the bottom once something is
// selected — the ink swatches, write, speak. Highlighting (S06) shares the
// toolbar, and so does the original (A60): a third verb, and a line above
// the inks saying the held word in the original, on glass of its own. While
// an end of the selection is part of a verse, "the verse", first on the
// bar, widens it to the whole verse (A62). Nothing above the bar is bare on
// the page (A66). Dismissed by tapping anywhere in the text.

enum ComposerMode: Equatable {
    case toolbar
    case writing
    case speaking
}

struct LeaveToolbar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let room: Room
    let range: VerseRange
    /// Paused rooms: only highlight shows, greyed, with one line (S02) —
    /// and the original's verb, which is reading (A60).
    let roomPaused: Bool
    var onHighlight: (Ink) -> Void
    var onWrite: () -> Void
    var onSpeak: () -> Void
    /// "the greek", "the hebrew", "the aramaic" — nil where the verses
    /// have no original words to show.
    var originalVerb: String? = nil
    /// The held word, or the selection, in the original (§7.5); nil where
    /// nothing under it links, which says nothing rather than something
    /// wrong.
    var originalLine: OriginalLine? = nil
    var onOriginal: () -> Void = {}
    /// "the verse", "the verses" — nil when the selection is whole verses
    /// already (A62).
    var wholeVerseVerb: String? = nil
    var onWholeVerse: () -> Void = {}
    /// Lay your ribbon at this verse (A77).
    var onLay: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 6) {
            if roomPaused {
                // Over the page, like the line: on the bar's glass, never
                // bare on the verses (A66).
                SmallCaps(Copy.newNotesNeedTheRoom, size: 12)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .ribbonGlass(in: Capsule())
            }
            if let originalLine {
                // It comes and goes as the handles find words and lose
                // them: a fade, never a movement.
                OriginalLineView(line: originalLine, onOpen: onOriginal)
                    .transition(.opacity)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 0) {
                    Text(range.formatted)
                        .font(RibbonType.uiMedium(18))
                        .foregroundStyle(Palette.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    // Says exactly what it does — the selection becomes the
                    // whole verse — and goes once it is whole, a fade.
                    if let wholeVerseVerb {
                        verb(wholeVerseVerb, action: onWholeVerse).transition(.opacity)
                    }
                    if let onLay {
                        verb(Copy.layRibbonShort, action: onLay)
                    }
                }
                .frame(minHeight: 44)
                .padding(.leading, 6)
                // Every ink, always in the same place: two rows of six
                // (I48). Paused: greyed and inert — the room reads
                // everything and writes nothing (S02, §08).
                ForEach([0, 6], id: \.self) { from in
                    HStack(spacing: 0) {
                        ForEach(Array(Ink.allCases.dropFirst(from).prefix(6)), id: \.self) { ink in
                            InkSwatch(ink: ink, isSelected: !roomPaused && ink == model.lastUsedInk) {
                                if !roomPaused { onHighlight(ink) }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .opacity(roomPaused ? 0.35 : 1)
                HStack(spacing: 8) {
                    if !roomPaused {
                        plate(Copy.noteVerb, "square.and.pencil", action: onWrite)
                        plate(Copy.speakVerb, "mic", action: onSpeak)
                    }
                    if let originalVerb {
                        // Reading, not writing: a paused room keeps this one.
                        plate(originalVerb, nil, cream: true, action: onOriginal)
                    }
                }
                .padding(.top, 6)
            }
            .padding(12)
            .frame(maxWidth: 440)
            .ribbonGlass(in: RoundedRectangle(cornerRadius: RibbonShape.group, style: .continuous), interactive: true)
            .padding(.horizontal, 12)
        }
        .animation(RibbonMotion.arrive, value: originalLine)
        .animation(RibbonMotion.arrive, value: wholeVerseVerb)
        // It rises from the foot of the page; under reduce motion it fades
        // in where it will be used (§11).
        .transition(reduceMotion
            ? AnyTransition.opacity
            : AnyTransition.move(edge: .bottom).combined(with: .opacity))
    }
}

private extension LeaveToolbar {
    func verb(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(RibbonType.uiMedium(16))
                .foregroundStyle(Palette.text)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }

    func plate(_ title: String, _ symbol: String?, cream: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol).font(.system(size: 16, weight: .medium)) }
                Text(title).font(RibbonType.uiMedium(17)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(cream ? BookCloth.ink : Palette.text)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                cream ? Palette.text : Palette.text.opacity(0.1),
                in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

struct InkSwatch: View {
    var ink: Ink
    var isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            // Drawn at 28 points, taken at 44 (§11).
            Circle()
                .fill(ink.color)
                .frame(width: 28, height: 28)
                .overlay {
                    if isSelected {
                        Circle().strokeBorder(Palette.text.opacity(0.7), lineWidth: 1.4)
                            .padding(-3)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.inkNamed(ink.displayName))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Write (S05): a composer sized to the note, growing as you type, anchored
/// above the keyboard. No formatting controls, no title, no character
/// limit shown. Save is a single control; no draft state.
struct WriteComposer: View {
    let verse: VerseAddress
    var initialText: String = ""
    /// Changes when the note being edited changes, so a switch mid-compose
    /// starts from that note's own words rather than a stale draft.
    var identity: String = ""
    var onSave: (String) -> Void
    var onCancel: () -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        composerBody.id(identity)
    }

    private var composerBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            SmallCaps(verse.formatted, size: 12)
            TextField("", text: $text, prompt: Text(Copy.whatYouWantToSay).foregroundStyle(Palette.muted), axis: .vertical)
                .font(RibbonType.ui(16))
                .foregroundStyle(Palette.text)
                .lineLimit(1...12)
                .focused($focused)
                .accessibilityLabel(Copy.whatYouWantToSay)
            HStack {
                // The way out is as easy to hit as the way on — it was the
                // height of its own letters.
                Button { onCancel() } label: {
                    Text(Copy.takeBack)
                        .font(RibbonType.ui(15))
                        .foregroundStyle(Palette.muted)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
                Spacer()
                Button {
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    onSave(trimmed)
                } label: {
                    SmallCaps(Copy.leaveIt, size: 13, color: Palette.chartreuse)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
                // ⌘↩ leaves the note — the convention a hardware-keyboard
                // iPad reader expects.
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(16)
        .paper(.card)
        .padding(.horizontal, 16)
        .readableColumn()
        .onAppear {
            text = initialText
            focused = true
        }
    }
}

/// Speak (S05): press and hold. The waveform draws live in your ink.
/// Release keeps it; drag away discards, with the waveform receding rather
/// than a confirmation.
struct SpeakControl: View {
    let ink: Ink
    let recorder: VoiceRecorder
    var onKeep: (URL, [Float]) -> Void
    var onDismiss: () -> Void

    @Environment(AppModel.self) private var model
    @State private var draggedAway = false
    @State private var deniedRoute = false
    @State private var storageFull = false

    var body: some View {
        VStack(spacing: 10) {
            if storageFull {
                // S25: a count about a device, not about a person.
                Text(Copy.noRoomOnPhone(5))
                    .font(RibbonType.ui(15))
                    .foregroundStyle(Palette.text)
                    .multilineTextAlignment(.center)
            } else if deniedRoute {
                // Refused once: one route to Settings, then never asked
                // again (S25).
                Text(Copy.micNeeded)
                    .font(RibbonType.ui(15))
                    .foregroundStyle(Palette.text)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    SmallCaps(Copy.openSettings, size: 13, color: Palette.chartreuse)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
            } else {
                HStack(spacing: 2) {
                    let peaks = recorder.livePeaks.suffix(80)
                    ForEach(Array(peaks.enumerated()), id: \.offset) { _, peak in
                        Capsule()
                            .fill(ink.color.opacity(draggedAway ? 0.25 : 1))
                            .frame(width: 2.5, height: max(3, CGFloat(peak) * 36))
                    }
                }
                .frame(height: 44)
                .frame(maxWidth: .infinity)
                .animation(.linear(duration: 0.05), value: recorder.livePeaks.count)

                SmallCaps(
                    draggedAway ? Copy.letGoToDiscard : Copy.releaseToLeaveIt,
                    size: 12,
                    color: draggedAway ? Palette.muted : Palette.text.opacity(0.7))
                    .contentTransition(.opacity)
            }
        }
        // Dragged away, the waveform recedes and the line under it turns
        // over — both on the let-go curve, where they used to switch.
        .animation(RibbonMotion.release, value: draggedAway)
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .ribbonGlass(in: RoundedRectangle(cornerRadius: 18))
        // While recording the whole control is one element with one
        // sentence; refused or out of room it stays a container, so the
        // one control that helps is still reachable.
        .accessibilityElement(children: (deniedRoute || storageFull) ? .contain : .ignore)
        .accessibilityLabel((deniedRoute || storageFull) ? "" : Copy.recordingAVoiceNote)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    draggedAway = abs(value.translation.height) > 70 || abs(value.translation.width) > 90
                }
                .onEnded { _ in
                    if draggedAway {
                        recorder.discard()
                        onDismiss()
                    } else if let kept = recorder.finish() {
                        onKeep(kept.url, kept.waveform)
                    } else {
                        onDismiss()  // a mis-touch, discarded silently
                    }
                })
        .onDisappear {
            // The composer leaving the screen for any reason — a tap in
            // the text, the book closing — ends the recording. The mic is
            // never left hot.
            if recorder.isRecording {
                recorder.discard()
            }
        }
        .task {
            if let free = LocalStore.freeMegabytes(), free < 20 {
                storageFull = true
                return
            }
            if recorder.microphoneUndecided {
                let granted = await recorder.requestAccess()
                if !granted {
                    deniedRoute = true
                    return
                }
            } else if !recorder.hasMicrophoneAccess {
                deniedRoute = true
                return
            }
            let url = await model.store.audioFileURL("\(UUID().uuidString).m4a")
            recorder.begin(to: url)
        }
    }
}
