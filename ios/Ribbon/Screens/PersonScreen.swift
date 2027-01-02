import SwiftUI
import RibbonCore

// S12 — a person: someone in this room. Not a profile — there is nothing to
// follow, nothing to score. No join date, no activity, no counts of
// anything they've done. Their ribbon in the open book's colour, and what they
// left here, in verse order (ledger A22a/A35, I49).

struct PersonScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let personID: UUID
    let room: Room
    /// The verse and the reading it lives in — a finished book's note
    /// opens that book (S12), not the open one.
    var onOpenVerse: (VerseAddress, UUID) -> Void

    private enum Leaving { case confirm, notes }
    @State private var leaving: Leaving?
    @State private var showInkPicker = false
    @State private var clothHeight: CGFloat = 360
    @State private var onCloth = true
    @State private var removal: ConfirmState?
    @State private var removing = false
    @State private var refusal: String?

    private var person: Person? { model.person(personID) }
    private var isMe: Bool { personID == model.me?.id }
    private var membership: Membership? { model.membership(of: personID, in: room.id) }

    /// What they've left in this room — the whole room, not only the open
    /// reading — in verse order (S12).
    private var theirNotes: [Note] {
        let readingIDs = Set(model.state.readings.filter { $0.roomID == room.id }.map(\.id))
        return model.state.notes
            .filter { readingIDs.contains($0.readingID) && $0.authorID == personID }
            .sorted { $0.verse < $1.verse }
    }

    var body: some View {
        GeometryReader { outer in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    cloth(safeTop: outer.safeAreaInsets.top)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { clothHeight = $0 }
                    page
                        .padding(.horizontal, PageInk.margin)
                        .padding(.top, 28)
                        .padding(.bottom, 24)
                        .readableColumn()
                }
            }
            .scrollIndicators(.hidden)
            .modifier(ClothUnderClock(clothHeight: clothHeight) { onCloth = $0 })
            .ignoresSafeArea(edges: .top)
            .wayBack { dismiss() }
        }
        .room()
        .clock(overLight: onCloth)
        .toolbar(.hidden, for: .navigationBar)
        .confirm(leaveDialog)
        // Looked at: their arrival is not news any more. On the way out, so
        // that the row that led here is not gone while it is being left.
        .onDisappear { model.sawArrive(personID, in: room) }
        .sheet(isPresented: $showInkPicker) {
            InkPickerSheet(room: room)
        }
    }

    // MARK: The cloth

    /// The group's open book, with this one ribbon hanging in it (I49).
    private func cloth(safeTop: CGFloat) -> some View {
        let ink = model.ribbonInk(of: personID, in: room)
        let face = model.portrait(personID)
        return VStack(alignment: .leading, spacing: 0) {
            PersonRibbon(ink: ink, letter: person?.monogram ?? "", width: 64, length: safeTop + 132)
                .frame(maxWidth: .infinity)
                .frame(height: safeTop + 148, alignment: .top)
            HStack(alignment: .center, spacing: 16) {
                if let face {
                    PortraitView(person: person, ink: ink, size: 72, image: face)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(person?.name ?? Copy.someone)
                        .font(RibbonType.displayMedium(40))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let picked = membership?.ink {
                        Text(picked.displayName)
                            .font(RibbonType.ui(18))
                            .foregroundStyle(BookCloth.quiet)
                            .accessibilityLabel(Copy.inkSpoken(yours: isMe, picked.displayName))
                    }
                }
            }
            if isMe, model.inkIsIdentity(in: room) {
                OutlinePlate(title: Copy.changeYourInk, tone: .cloth) { showInkPicker = true }
                    .padding(.top, 20)
            } else if !isMe, !room.isPaused, let person, membership != nil {
                // Together has it for the one other person; with more, it is
                // here, on each one's own page.
                ThinkingOfThem(person: person, ink: ink)
                    .padding(.top, 20)
            }
        }
        .foregroundStyle(BookCloth.ink)
        .padding(.horizontal, PageInk.margin)
        .padding(.bottom, 12)
        .readableColumn()
        .cloth(BookCloth.color(model.openReading(in: room)?.bookID ?? "RUT"))
    }

    // MARK: Under it

    private var page: some View {
        VStack(alignment: .leading, spacing: 0) {
            if theirNotes.isEmpty {
                Text(Copy.nothingLeftHereYet)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
            } else {
                SettingsGroup(title: isMe ? Copy.whatYouLeft : Copy.whatTheyLeft(firstName(person?.name ?? Copy.someone))) {
                    ForEach(theirNotes) { note in
                        LeftNoteTile(note: note, room: room, mine: isMe, ink: membership?.ink ?? .clay) {
                            onOpenVerse(note.verse, note.readingID)
                        }
                    }
                }
            }

            if isMe {
                OutlinePlate(title: Copy.leaveThisRoom, destructive: true) { leaving = .confirm }
                    .padding(.top, 48)
            } else if model.mayRemove(personID, from: room) {
                // Whoever keeps the room can take somebody out (A79).
                let name = firstName(person?.name ?? Copy.someone)
                OutlinePlate(title: Copy.remove(name), destructive: true) {
                    removal = ConfirmState(question: Copy.removeQuestion(name), choices: [
                        ConfirmChoice(Copy.removeKeepingNotes, destructive: true) { remove(andWhatTheyLeft: false) },
                        ConfirmChoice(Copy.removeAndNotes, destructive: true) { remove(andWhatTheyLeft: true) },
                    ])
                }
                .disabled(removing)
                .confirm($removal, dismissTitle: Copy.neverMind)
                .padding(.top, 48)
                if let refusal {
                    Text(refusal)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(PageInk.muted)
                        .padding(.top, 12)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One dialog whose question changes: "Leave this room?" and then, on
    /// yes, "Leave your notes behind?" — leaving them is the default and
    /// taking them back is possible and never the default (§6.8).
    private var leaveDialog: Binding<ConfirmState?> {
        Binding(
            get: {
                switch leaving {
                case nil: return nil
                case .confirm:
                    return ConfirmState(question: Copy.leaveRoomConfirm, choices: [
                        ConfirmChoice(Copy.leaveThisRoom, destructive: true) { leaving = .notes },
                    ])
                case .notes:
                    return ConfirmState(question: Copy.leaveNotesQuestion, choices: [
                        ConfirmChoice(Copy.leaveThem) { leave(keepNotes: true) },
                        ConfirmChoice(Copy.takeThemBack, destructive: true) { leave(keepNotes: false) },
                    ])
                }
            },
            set: { if $0 == nil { leaving = nil } })
    }

    private func remove(andWhatTheyLeft: Bool) {
        removing = true
        refusal = nil
        Task {
            defer { removing = false }
            do {
                try await model.remove(personID, from: room, andWhatTheyLeft: andWhatTheyLeft)
                dismiss()
            } catch {
                refusal = Copy.serverUnreachable
            }
        }
    }

    private func leave(keepNotes: Bool) {
        leaving = nil
        model.leaveRoom(room, keepNotesBehind: keepNotes)
        dismiss()
    }
}

/// One thing they left, drawn as Saved draws it: the words once you have
/// found them (or they are yours) — otherwise only that it is waiting —
/// and the verse under them. Finding is done on the page, not here.
private struct LeftNoteTile: View {
    @Environment(AppModel.self) private var model
    let note: Note
    let room: Room
    let mine: Bool
    let ink: Ink
    var action: () -> Void

    private var found: Bool {
        mine || (model.me.map { note.foundBy.contains($0.id) } ?? false)
    }

    private var words: String? {
        guard found else { return nil }
        return note.kind == .voice ? note.transcript : note.body
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 16) {
                LogoRibbon()
                    .fill(ink.color)
                    .opacity(note.isPending ? 0.5 : 1)
                    .frame(width: 12, height: 40)
                VStack(alignment: .leading, spacing: 4) {
                    if let words, !words.isEmpty {
                        Text(words)
                            .font(RibbonType.ui(18))
                            .foregroundStyle(Palette.text)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if !found {
                        Text(Copy.waitsAtTheVerse).font(RibbonType.ui(18)).foregroundStyle(Palette.text)
                    } else {
                        Label(Copy.voiceNote, systemImage: "waveform").font(RibbonType.ui(18)).foregroundStyle(Palette.text)
                    }
                    Text(note.verse.formatted).font(RibbonType.ui(16)).foregroundStyle(PageInk.muted)
                }
                Spacer(minLength: 8)
                Chevron().frame(height: 40)
            }
            .padding(.horizontal, RibbonShape.textInset)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, minHeight: RibbonShape.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
            .tile()
        }
        .buttonStyle(.pressable)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            (note.kind == .voice ? Copy.aVoiceNoteAt(note.verse.formatted) : Copy.aNoteAt(note.verse.formatted))
            + (words.map { ". \($0)" } ?? (found ? "" : ". \(Copy.notYetFound)")))
    }
}

/// Picking an ink when colour is identity (§4.5, §6.7) — an invitation, not
/// an interruption. The twelve inks are ribbons hanging from two rules, six
/// to a rule and round the wheel (A67, A70), each in a 44 point column:
/// yours pulled further down than the rest, one somebody else holds drawn
/// short and faint. Which is yours is said by a ribbon's length, a shape,
/// and not by its colour or a ring.
struct InkPickerSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room
    /// A colour has been taken and the sheet is on its way out.
    @State private var choosing = false

    var body: some View {
        let mine = model.myMembership(in: room)?.ink
        let taken = Dictionary(
            model.members(of: room).compactMap { member -> (Ink, String)? in
                guard let ink = member.ink, ink != mine else { return nil }
                return (ink, firstName(model.person(member.personID)?.name ?? Copy.someone))
            }, uniquingKeysWith: { first, _ in first })
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Spacer()
                    PersonRibbon(ink: mine ?? .indigo, letter: model.me?.monogram ?? "", width: 64, length: 150)
                    Spacer()
                }
                Text(Copy.yourColourIn)
                    .font(RibbonType.displayMedium(28))
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 24)
                Text(mine?.displayName ?? "")
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
                InkGrid(chosen: mine, taken: taken) { ink in
                    guard !choosing else { return }
                    choosing = true
                    model.pickInk(ink, in: room)
                    // The ribbon takes the colour before the sheet goes, so
                    // the choice is seen to be taken.
                    DispatchQueue.main.asyncAfter(deadline: .now() + RibbonMotion.arriveDuration * 2) { dismiss() }
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 24)
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .presentationBackground(Palette.ground)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
