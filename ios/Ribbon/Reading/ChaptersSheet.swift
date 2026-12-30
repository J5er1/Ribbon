import SwiftUI
import RibbonCore

// The chapter list (ledger A31): a sheet on the ground with the book's
// name, the ribbon if it is somewhere worth going, and the chapters as a
// grid of numbers, the same ones Books has (I48): the one you are in takes
// the book's own colour. Where the ribbon is, a line in the accent at the
// tile's foot.
// Addresses, never scores: nothing here says how far along anybody is.

struct ChaptersSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let reading: Reading
    let currentChapter: Int
    var onGo: (Int) -> Void

    private let columns = [GridItem(.adaptive(minimum: 48), spacing: 8)]

    var body: some View {
        let book = Bible.book(id: reading.bookID)
        let ribbon = model.ribbonWorthOffering(in: reading)
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(book?.name ?? reading.bookID)
                    .font(RibbonType.displayMedium(28))
                    .foregroundStyle(Palette.text)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 36)

                if let ribbon, let book {
                    let mine = model.me?.id == ribbon.personID
                    let reference = "\(book.chapterHeading(ribbon.chapter)):\(ribbon.verse)"
                    Button {
                        onGo(ribbon.chapter)
                    } label: {
                        HStack(spacing: 12) {
                            Text(mine
                                ? Copy.youLeftTheRibbonAt(reference)
                                : Copy.ribbonIsAt(model.person(ribbon.personID).map { firstName($0.name) }, reference))
                                .font(RibbonType.uiMedium(18))
                                .foregroundStyle(Palette.text)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Text(Copy.goThere).font(RibbonType.uiMedium(16)).foregroundStyle(Palette.chartreuse)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .frame(minHeight: RibbonShape.rowHeight)
                        .contentShape(Rectangle())
                        .paper(.row)
                    }
                    .buttonStyle(.pressable)
                }

                QuietLine(Copy.chooseAChapter)

                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(1...(book?.chapterCount ?? 1), id: \.self) { n in
                        ChapterTile(
                            number: n,
                            cloth: BookCloth.color(reading.bookID),
                            heading: book?.chapterHeading(n) ?? "\(n)",
                            here: n == currentChapter,
                            ribbon: ribbon?.chapter == n
                        ) { onGo(n) }
                    }
                }
            }
            .padding(.horizontal, RibbonShape.screenMargin)
            .padding(.bottom, 40)
            .readableColumn()
        }
        .scrollIndicators(.hidden)
        .room()
        .presentationBackground(Palette.ground)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct ChapterTile: View {
    let number: Int
    let cloth: Color
    let heading: String
    let here: Bool
    let ribbon: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ChapterNumber(chapter: number, here: here, cloth: cloth)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .bottom) {
                    if ribbon {
                        Capsule().fill(here ? BookCloth.ink : Palette.chartreuse)
                            .frame(width: 16, height: 2)
                            .padding(.bottom, 6)
                    }
                }
        }
        .buttonStyle(.pressable)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(here ? [.isButton, .isSelected] : .isButton)
    }

    private var label: String {
        switch (here, ribbon) {
        case (true, true): return Copy.chapterYouAreHereWithRibbon(heading)
        case (true, false): return Copy.chapterYouAreHere(heading)
        case (false, true): return Copy.chapterHasRibbon(heading)
        case (false, false): return heading
        }
    }
}
