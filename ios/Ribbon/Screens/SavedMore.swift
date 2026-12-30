import SwiftUI
import RibbonCore

// The two shelves of Saved that are about the two of you (A77): words kept
// and given, and what you said you would talk about.

struct KeptWords: View {
    @Environment(AppModel.self) private var model
    let room: Room
    var query: String
    var onOpen: (Reading, ReadingPlace?) -> Void

    var body: some View {
        let kept = Exchanges.words(in: model.exchanges(in: room)).filter { one in
            guard query.count >= 2, let word = one.word else { return true }
            return [word.translit, word.rendering, word.meaning, one.verse?.formatted, one.body]
                .contains { $0?.localizedStandardContains(query) == true }
        }
        VStack(alignment: .leading, spacing: 12) {
            if kept.isEmpty {
                Text(query.count < 2 ? Copy.noWordsKept : Copy.nothingMatches)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(kept) { one in
                if let word = one.word { card(one, word) }
            }
        }
        .padding(.top, 24)
    }

    private func card(_ one: Exchange, _ word: GivenWord) -> some View {
        let reading = model.state.readings.first { $0.id == one.readingID }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                WordSpecimen(word: word, size: 40)
                Spacer(minLength: 8)
                if WordVoice.canSay(hebrew: word.isHebrew) {
                    RoundControl(symbol: "speaker.wave.2", label: Copy.hearIt, tone: .cloth) {
                        WordVoice.shared.say(word)
                    }
                }
            }
            if let body = one.body {
                Text(body)
                    .font(RibbonType.ui(18))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                LogoRibbon()
                    .fill(model.ribbonInk(of: one.personID, in: room).color)
                    .frame(width: 10, height: 24)
                Text([one.verse?.formatted, one.body == nil && one.toID == nil ? nil : Copy.givenBy(model.otherName(one.personID))]
                    .compactMap { $0 }.joined(separator: ". "))
                    .font(RibbonType.uiMedium(16))
            }
        }
        .foregroundStyle(BookCloth.ink)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.text, in: RoundedRectangle(cornerRadius: RibbonShape.medium, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { if let reading, let verse = one.verse { onOpen(reading, .verse(verse)) } }
        .contextMenu {
            if one.personID == model.me?.id {
                Button(Copy.takeItBack, role: .destructive) { model.takeBack(one) }
            }
        }
    }
}

struct ToTalkAbout: View {
    @Environment(AppModel.self) private var model
    let room: Room
    var onOpen: (Reading, ReadingPlace?) -> Void

    var body: some View {
        let things = Exchanges.toTalkAbout(in: model.exchanges(in: room)).compactMap { model.marked($0) }
        VStack(alignment: .leading, spacing: 0) {
            if things.isEmpty {
                Text(Copy.nothingToTalkAbout)
                    .font(RibbonType.ui(18))
                    .foregroundStyle(PageInk.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(things) { thing in row(thing) }
        }
        .padding(.top, 24)
    }

    private func row(_ thing: Marked) -> some View {
        let reading = model.state.readings.first { reading in
            switch thing {
            case .mark(let mark): reading.id == mark.readingID
            case .note(let note): reading.id == note.readingID
            }
        }
        return VStack(alignment: .leading, spacing: 12) {
            Button { if let reading { onOpen(reading, .verse(thing.range.start)) } } label: {
                VStack(alignment: .leading, spacing: 8) {
                    if let quote = model.quote(thing.range, room: room) {
                        Text(quote)
                            .font(RibbonType.scripture(20))
                            .lineSpacing(4)
                            .foregroundStyle(Palette.text)
                            .lineLimit(5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(thing.range.formatted)
                        .font(RibbonType.ui(16))
                        .foregroundStyle(PageInk.muted)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            Conversation(room: room, marked: thing)
            Button {
                withAnimation(RibbonMotion.settle) { model.toggleTalkLater(about: thing.id, in: room, reading: reading) }
            } label: {
                Label(Copy.weTalked, systemImage: "checkmark")
                    .font(RibbonType.uiMedium(16))
                    .foregroundStyle(Palette.text)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(PageInk.field, in: RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous))
            }
            .buttonStyle(.pressable)
        }
        .padding(.vertical, 20)
        .overlay(alignment: .bottom) { HairlineRule() }
    }
}
