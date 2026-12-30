import SwiftUI
import PhotosUI
import RibbonCore

// Settings (I48). Owner: *"settings was always something that felt poorly
// designed"*. Each thing here is shown as what it is before it is named:
// the page is a piece of your page, your ribbon is your ribbon, the night
// is a moon. The four that are changed most are pictures; the rest are
// lines under them.

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    var onClose: () -> Void
    var onText: () -> Void
    var onRoom: () -> Void
    var onDownloads: () -> Void
    var onNotifications: () -> Void
    var onWhatsNew: () -> Void
    var onBeingFound: () -> Void

    @State private var showRibbon = false
    @State private var showRound = false
    @State private var deleting: ConfirmState?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.settings)
                    .font(RibbonType.displayMedium(40))
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 24)
                    .padding(.bottom, 20)

                pageTile
                // Side by side while the words fit beside each other.
                let columns = typeSize.isAccessibilitySize ? 1 : 2
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
                    ribbonTile
                    roomTile
                    toldTile
                    quietTile
                }
                .padding(.top, 12)

                VStack(alignment: .leading, spacing: 0) {
                    line(Copy.downloadsTitle, action: onDownloads)
                    if model.discoveryAvailable { line(Copy.beingFound, action: onBeingFound) }
                    line(Copy.whatsNewRow, action: onWhatsNew)
                    line(Copy.howToUse) { showRound = true }
                }
                .padding(.top, 20)

                AccountSection()
                    .padding(.top, 36)
                if model.remote != nil {
                    OutlinePlate(title: Copy.deleteAccount, destructive: true, action: askAboutDeleting)
                        .padding(.top, 24)
                }
                smallPrint.padding(.top, 36)
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 24)
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        // The way out is where the thumb is.
        .safeAreaInset(edge: .bottom, alignment: .leading, spacing: 0) {
            RoundControl(symbol: "chevron.left", label: Copy.close, action: onClose)
                .keyboardShortcut(.cancelAction)
                .padding(.leading, PageInk.margin)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    // The list goes into the dark before it reaches the way
                    // out.
                    LinearGradient(
                        stops: [
                            .init(color: Palette.ground.opacity(0), location: 0),
                            .init(color: Palette.ground, location: 0.45),
                        ],
                        startPoint: .top, endPoint: .bottom)
                        .padding(.top, -28)
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                }
        }
        .room()
        .toolbar(.hidden, for: .navigationBar)
        .confirm($deleting, dismissTitle: Copy.neverMind)
        .sheet(isPresented: $showRibbon) {
            if let room = model.currentRoom { YourRibbonSheet(room: room) }
        }
        .fullScreenCover(isPresented: $showRound) { RoundTour { showRound = false } }
    }

    private func line(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { PageRow(title) }.buttonStyle(.pressable)
    }

    // MARK: The four

    private static let lengths: [CGFloat] = [72, 92, 62, 84]

    /// The page as you read it: your place, in your face, at your size.
    private var pageTile: some View {
        let settings = model.settings
        let words = model.words(room: model.currentRoom)
        let version = TranslationRegistry.translation(for: words)?.displayName ?? words.displayName
        let reading = model.currentRoom.flatMap { model.openReading(in: $0) }
        let place = reading.map { model.myPosition(in: $0) } ?? VerseAddress(bookID: "RUT", chapter: 1, verse: 16)
        let text = model.scripture.verseText(place, translation: words)
            ?? model.scripture.verseText(place, translation: .bsb) ?? ""
        return Button(action: onText) {
            VStack(alignment: .leading, spacing: 12) {
                Text(text.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(RibbonType.scripture(CGFloat(settings.scriptureSize), weight: settings.weight(boldText: false), face: settings.face))
                    .foregroundStyle(Palette.text)
                    .lineSpacing(6)
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
                TileWords(title: Copy.thePage, detail: Copy.pageDetail(settings.face.name, version))
            }
            .settingsTile(minHeight: 0)
        }
        .buttonStyle(.pressable)
    }

    private var ribbonTile: some View {
        let ink = model.currentRoom.flatMap { room in model.me.map { model.ribbonInk(of: $0.id, in: room) } } ?? .indigo
        return Button { showRibbon = true } label: {
            VStack(alignment: .leading, spacing: 0) {
                PersonRibbon(ink: ink, letter: model.me?.monogram ?? "", width: 40, length: 96)
                Spacer(minLength: 16)
                TileWords(title: Copy.yourRibbon, detail: "\(model.me?.name ?? ""), \(ink.displayName)")
            }
            .settingsTile(hung: true)
        }
        .buttonStyle(.pressable)
    }

    private var roomTile: some View {
        let room = model.currentRoom
        return Button(action: onRoom) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 4) {
                    if let room {
                        ForEach(Array(model.members(of: room).prefix(4).enumerated()), id: \.element.id) { index, member in
                            PersonRibbon(
                                ink: model.ribbonInk(of: member.personID, in: room),
                                width: 24, length: Self.lengths[index], delay: Double(index) * 0.06)
                        }
                    }
                }
                Spacer(minLength: 16)
                TileWords(
                    title: room.map { model.spokenName(of: $0) } ?? Copy.yourReading,
                    detail: Copy.aboutThisRoomDetail)
            }
            .settingsTile(hung: true)
        }
        .buttonStyle(.pressable)
    }

    private var toldTile: some View {
        // A note, half out of the tile, as one half out of a pocket.
        let name = model.currentRoom.flatMap { room in
            model.members(of: room).first { $0.personID != model.me?.id }
                .flatMap { model.person($0.personID) }.map { firstName($0.name) }
        }
        return Button(action: onNotifications) {
            VStack(alignment: .leading, spacing: 0) {
                // Laid over the tile, so that a long one runs off its edge
                // rather than widening it.
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .overlay(alignment: .leading) {
                        Text(Copy.leftNotes([name ?? Copy.someone], voice: false, several: false))
                            .font(RibbonType.uiMedium(16))
                            .foregroundStyle(BookCloth.ink)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(14)
                            .background(Palette.text, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
                    }
                    .accessibilityHidden(true)
                Spacer(minLength: 16)
                TileWords(title: Copy.whatYoureTold, detail: Copy.whatYoureToldDetail)
            }
            .settingsTile()
        }
        .buttonStyle(.pressable)
    }

    private var quietTile: some View {
        let settings = model.settings
        let off = settings.quietHoursStart == settings.quietHoursEnd
        return Button(action: onNotifications) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(Ink.indigo.color.opacity(off ? 0.4 : 1))
                    .frame(height: 48)
                    .accessibilityHidden(true)
                Spacer(minLength: 16)
                TileWords(
                    title: Copy.quietHours,
                    detail: off ? Copy.quietHoursOff
                        : Copy.quietFrom(Self.clock(settings.quietHoursStart), Self.clock(settings.quietHoursEnd)))
            }
            .settingsTile()
        }
        .buttonStyle(.pressable)
    }

    /// Minutes past midnight, on the phone's own clock.
    private static func clock(_ minutes: Int) -> String {
        let day = Calendar.current.startOfDay(for: .now)
        let time = Calendar.current.date(bySettingHour: (minutes / 60) % 24, minute: minutes % 60, second: 0, of: day) ?? day
        return time.formatted(date: .omitted, time: .shortened)
    }

    // MARK: The end

    private var smallPrint: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Copy.colophonSetIn(model.settings.face.name))
            Text(Copy.originalCredit)
            Text(Copy.versionLine(build))
        }
        .font(RibbonType.ui(14))
        .foregroundStyle(PageInk.muted)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The version and its build: which build a phone has is the first
    /// thing a test on two phones needs to know.
    private var build: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? version : "\(version) (\(build))"
    }

    private func askAboutDeleting() {
        // §6.8: the "leave your notes behind?" question, asked once, at
        // deletion. Neither answer is the quiet one.
        deleting = ConfirmState(question: Copy.leaveNotesQuestion, choices: [
            ConfirmChoice(Copy.deleteAndLeaveThem, destructive: true) {
                onClose()
                model.deleteAccount(keepNotesBehind: true)
            },
            ConfirmChoice(Copy.deleteAndTakeThemBack, destructive: true) {
                onClose()
                model.deleteAccount(keepNotesBehind: false)
            },
        ])
    }
}

private struct TileWords: View {
    var title: String
    var detail: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(RibbonType.uiMedium(18))
                .foregroundStyle(Palette.text)
            Text(detail)
                .font(RibbonType.ui(16))
                .foregroundStyle(PageInk.muted)
                .lineLimit(2)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private extension View {
    /// `hung`: what is in it hangs from its top edge.
    func settingsTile(hung: Bool = false, minHeight: CGFloat = 184) -> some View {
        padding(.horizontal, 18)
            .padding(.bottom, 18)
            .padding(.top, hung ? 0 : 20)
            .frame(maxWidth: .infinity, minHeight: minHeight, maxHeight: .infinity, alignment: .topLeading)
            .background(PageInk.raised)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .accessibilityElement(children: .combine)
    }
}

// MARK: - The inks

/// The twelve, to pick one from. An ink somebody here already is cannot be
/// picked: a colour is a person.
struct InkGrid: View {
    var chosen: Ink?
    /// Who has which.
    var taken: [Ink: String] = [:]
    var ground = Palette.text
    var onChoose: (Ink) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 6), spacing: 8) {
            ForEach(Ink.allCases, id: \.self) { ink in
                let holder = taken[ink]
                Button { onChoose(ink) } label: {
                    Circle()
                        .fill(ink.color.opacity(holder == nil ? 1 : 0.22))
                        .frame(width: 34, height: 34)
                        .overlay {
                            // Whose it is, so that it is not a hole.
                            if let holder {
                                Text(holder.prefix(1).uppercased())
                                    .font(.custom("AlegreyaSans-Medium", fixedSize: 16))
                                    .foregroundStyle(ink.color)
                            }
                        }
                        .overlay {
                            Circle()
                                .strokeBorder(ground, lineWidth: 2.5)
                                .frame(width: 46, height: 46)
                                .scaleEffect(chosen == ink ? 1 : 0.7)
                                .opacity(chosen == ink ? 1 : 0)
                        }
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .disabled(holder != nil)
                .accessibilityLabel(holder.map { "\(ink.displayName). \(Copy.takenBy($0))" } ?? ink.displayName)
                .accessibilityAddTraits(chosen == ink ? [.isSelected] : [])
            }
        }
        .animation(RibbonMotion.touched, value: chosen)
    }
}

/// Your ribbon: your name, your face, and your colour with the people you
/// are reading with.
struct YourRibbonSheet: View {
    @Environment(AppModel.self) private var model
    let room: Room

    @State private var name = ""
    @State private var portraitItem: PhotosPickerItem?
    @FocusState private var naming: Bool

    var body: some View {
        let me = model.me
        let mine = me.map { model.ribbonInk(of: $0.id, in: room) } ?? .indigo
        let face = me.flatMap { model.portrait($0.id) }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 20) {
                    PersonRibbon(ink: mine, letter: me?.monogram ?? "", width: 56, length: 148)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.yourRibbon)
                            .font(RibbonType.displayMedium(28))
                            .foregroundStyle(Palette.text)
                            .accessibilityAddTraits(.isHeader)
                        Text(Copy.yourRibbonLede)
                            .font(RibbonType.ui(18))
                            .foregroundStyle(PageInk.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 40)
                }
                NameField(name: $name, focused: $naming, onSubmit: commit)
                    .padding(.top, 24)
                PhotosPicker(selection: $portraitItem, matching: .images) {
                    PageRow(face == nil ? Copy.addAFace : Copy.changeYourPortrait) {
                        PortraitView(person: me, ink: mine, size: 48, image: face)
                    }
                }
                .buttonStyle(.pressable)
                .padding(.top, 8)
                Text(Copy.yourColourIn)
                    .font(RibbonType.uiMedium(18))
                    .foregroundStyle(Palette.text)
                    .padding(.top, 24)
                    .padding(.bottom, 12)
                InkGrid(chosen: mine, taken: model.inksTaken(in: room)) { model.pickInk($0, in: room) }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .room()
        .presentationBackground(Palette.ground)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear { name = model.me?.name ?? "" }
        .onChange(of: naming) { _, on in if !on { commit() } }
        .onDisappear { commit() }
        .onChange(of: portraitItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self),
                   let jpeg = downsampledJPEG(data) {
                    await model.setPortrait(jpeg)
                }
            }
        }
    }

    private func commit() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            name = model.me?.name ?? ""
        } else if trimmed != model.me?.name {
            model.updateMe(name: trimmed)
        }
    }
}

extension AppModel {
    /// The inks other people here are, and who.
    func inksTaken(in room: Room) -> [Ink: String] {
        var taken: [Ink: String] = [:]
        for member in members(of: room) where member.personID != me?.id {
            taken[ribbonInk(of: member.personID, in: room)] = firstName(person(member.personID)?.name ?? Copy.someone)
        }
        return taken
    }
}

/// A field for a name, set in the type names are set in.
struct NameField: View {
    @Binding var name: String
    var prompt = Copy.yourName
    var fill = PageInk.field
    var focused: FocusState<Bool>.Binding
    var onSubmit: () -> Void = {}

    var body: some View {
        TextField("", text: $name, prompt: Text(prompt).foregroundStyle(PageInk.muted))
            .font(RibbonType.display(22))
            .foregroundStyle(Palette.text)
            .submitLabel(.done)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .focused(focused)
            .onSubmit(onSubmit)
            .padding(.horizontal, 18)
            .frame(minHeight: 60)
            .background(fill, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
                    .strokeBorder(Palette.chartreuse.opacity(focused.wrappedValue ? 0.8 : 0), lineWidth: 1.5)
            }
            .animation(RibbonMotion.arrive, value: focused.wrappedValue)
            .contentShape(Rectangle())
            .onTapGesture { focused.wrappedValue = true }
            .accessibilityLabel(prompt)
    }
}
