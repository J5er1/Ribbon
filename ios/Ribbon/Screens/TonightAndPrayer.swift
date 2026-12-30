import SwiftUI
import RibbonCore

// Tonight, and prayer (A77): the two things people who read together ask of
// one another. Each is asked once, in a sentence, and nobody is ever told
// who said no, or nothing.

// MARK: - Tonight

/// The evening as a row on Home: asked, answered, or offered.
struct TonightRow: View {
    @Environment(AppModel.self) private var model
    let room: Room
    @State private var open = false

    var body: some View {
        let evening = model.evening(in: room)
        Button { open = true } label: {
            PageRow(title(evening), detail: detail(evening)) {
                RowDisc(symbol: "moon.stars", color: disc(evening), ink: isOpen(evening) ? Palette.text : BookCloth.ink)
            }
        }
        .buttonStyle(.pressable)
        .sheet(isPresented: $open) { TonightSheet(room: room) }
    }

    private func isOpen(_ evening: Evening) -> Bool {
        switch evening {
        case .open, .declined: true
        default: false
        }
    }

    private func disc(_ evening: Evening) -> Color {
        switch evening {
        case .open, .declined: PageInk.field
        case .invited(let ask), .asked(let ask), .agreed(let ask, _): model.ribbonInk(of: ask.personID, in: room).color
        }
    }

    private func title(_ evening: Evening) -> String {
        switch evening {
        case .open, .declined: Copy.readTogetherQuestion
        case .invited(let ask): Copy.asksToRead(model.otherName(ask.personID) ?? Copy.someone)
        case .asked: Copy.youAsked(model.others(in: room))
        case .agreed: Copy.readingWithThem(names(evening))
        }
    }

    private func detail(_ evening: Evening) -> String {
        switch evening {
        case .open: Copy.readTogetherDetail
        case .declined: Copy.changeYourMind
        case .invited(let ask), .asked(let ask), .agreed(let ask, _): Copy.eveningWhen(ask.at ?? ask.createdAt)
        }
    }

    private func names(_ evening: Evening) -> [String] {
        model.company(evening).map { model.otherName($0) ?? Copy.someone }
    }
}

struct TonightSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room
    @State private var hour = Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: Date()) ?? Date()

    var body: some View {
        let evening = model.evening(in: room)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch evening {
                case .open: ask
                case .invited(let ask), .declined(let ask): answer(ask)
                case .asked(let ask):
                    heading(Copy.eveningWhen(ask.at ?? ask.createdAt), Copy.youAsked(model.others(in: room)))
                    OutlinePlate(title: Copy.takeItBack) {
                        model.takeBack(ask)
                        model.remindOfTheEvening(in: room)
                        dismiss()
                    }
                    .padding(.top, 28)
                case .agreed(let ask, _):
                    heading(
                        Copy.eveningWhen(ask.at ?? ask.createdAt),
                        Copy.readingWithThem(model.company(evening).map { model.otherName($0) ?? Copy.someone })
                            + ". " + Copy.youllBeReminded)
                    OutlinePlate(title: Copy.iCantMakeIt) {
                        if ask.personID == model.me?.id {
                            model.takeBack(ask)
                            model.remindOfTheEvening(in: room)
                        } else {
                            model.answer(ask, false, in: room)
                        }
                        dismiss()
                    }
                    .padding(.top, 28)
                }
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 24)
        }
        .exchangeSheet([.medium, .large])
    }

    private func heading(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(RibbonType.displayMedium(28))
                .foregroundStyle(Palette.text)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(RibbonType.ui(18))
                .foregroundStyle(PageInk.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 36)
    }

    private var ask: some View {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: hour)
        let when = Exchanges.hour((parts.hour ?? 21) * 60 + (parts.minute ?? 0), from: Date(), in: .current)
        return VStack(alignment: .leading, spacing: 0) {
            heading(Copy.pickATime, Copy.eveningWhen(when))
            DatePicker("", selection: $hour, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .frame(height: 170)
                .clipped()
                .padding(.top, 8)
            Bookplate(title: Copy.askThem(model.others(in: room))) {
                model.askTonight(at: when, in: room)
                Task { await model.askForNotificationsOnce() }
                dismiss()
            }
            .padding(.top, 12)
        }
    }

    private func answer(_ ask: Exchange) -> some View {
        let name = model.otherName(ask.personID) ?? Copy.someone
        return VStack(alignment: .leading, spacing: 12) {
            heading(Copy.eveningWhen(ask.at ?? ask.createdAt), Copy.asksToRead(name))
                .padding(.bottom, 16)
            Bookplate(title: Copy.yesIllBeThere) {
                model.answer(ask, true, in: room)
                Task { await model.askForNotificationsOnce() }
                dismiss()
            }
            OutlinePlate(title: Copy.notTonight) {
                model.answer(ask, false, in: room)
                dismiss()
            }
            Text(Copy.notTold(name))
                .font(RibbonType.ui(16))
                .foregroundStyle(PageInk.muted)
        }
    }
}

// MARK: - Prayer

/// What people here have asked for, and the way to ask.
struct PrayerSection: View {
    @Environment(AppModel.self) private var model
    let room: Room
    @State private var asking = false

    var body: some View {
        let prayers = Exchanges.prayers(in: model.exchanges(in: room))
        VStack(alignment: .leading, spacing: 0) {
            Text(Copy.prayingTitle)
                .font(RibbonType.displayMedium(22))
                .foregroundStyle(Palette.text)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 4)
            // The last few. An old one is not a debt.
            ForEach(prayers.prefix(6)) { prayer in row(prayer) }
            Button { asking = true } label: {
                PageRow(Copy.askForPrayer, detail: Copy.askForPrayerDetail) {
                    RowDisc(symbol: "plus", color: PageInk.field, ink: Palette.text)
                }
            }
            .buttonStyle(.pressable)
        }
        .sheet(isPresented: $asking) { PraySheet(room: room) }
    }

    private func row(_ prayer: Exchange) -> some View {
        let mine = prayer.personID == model.me?.id
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 14) {
                LogoRibbon()
                    .fill(model.ribbonInk(of: prayer.personID, in: room).color)
                    .frame(width: 12, height: 40)
                VStack(alignment: .leading, spacing: 4) {
                    Text(prayer.body ?? "")
                        .font(RibbonType.scripture(18))
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(model.otherName(prayer.personID) ?? Copy.you)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(PageInk.muted)
                }
            }
            PrayedPlate(room: room, prayer: prayer, small: true)
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { HairlineRule() }
        .contextMenu {
            if mine { Button(Copy.takeItBack, role: .destructive) { model.takeBack(prayer) } }
        }
    }
}

/// "I've prayed", said or taken back; on your own, who has.
struct PrayedPlate: View {
    @Environment(AppModel.self) private var model
    let room: Room
    let prayer: Exchange
    var small = false

    var body: some View {
        let who = Exchanges.prayed(for: prayer.id, in: model.exchanges(in: room))
        if prayer.personID == model.me?.id {
            if !who.isEmpty {
                Text(Copy.havePrayed(who.map { model.otherName($0) ?? Copy.you }))
                    .font(RibbonType.ui(16))
                    .foregroundStyle(PageInk.muted)
                    .padding(.leading, small ? 26 : 0)
            }
        } else {
            let said = model.me.map { who.contains($0.id) } ?? false
            Button { model.toggle(.prayed, about: prayer.id, in: room, reading: nil) } label: {
                Label(said ? Copy.youPrayed : Copy.iPrayed, systemImage: said ? "checkmark" : "hands.and.sparkles")
                    .font(RibbonType.uiMedium(16))
                    .foregroundStyle(said ? BookCloth.ink : Palette.text)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(
                        said ? Palette.text : PageInk.field,
                        in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            }
            .buttonStyle(.pressable)
            .animation(RibbonMotion.touched, value: said)
            .padding(.leading, small ? 26 : 0)
        }
    }
}

struct PraySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: Room
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        let others = model.others(in: room)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(Copy.whatCanTheyPray(others))
                    .font(RibbonType.displayMedium(28))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 36)
                SayingBox(text: $text, prompt: Copy.oneLineIsPlenty, focus: $focused)
                    .padding(.top, 20)
                Bookplate(
                    title: Copy.shareWith(others),
                    ready: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                        model.say(.prayer, in: room, body: text)
                        dismiss()
                    }
                    .padding(.top, 16)
            }
            .padding(.horizontal, PageInk.margin)
            .padding(.bottom, 24)
        }
        .exchangeSheet()
        .onAppear { focused = true }
    }
}
