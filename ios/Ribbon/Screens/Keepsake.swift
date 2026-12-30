import SwiftUI
import RibbonCore

// A finished book, kept (A77): its own colour, the ribbons of whoever read
// it hanging in it together, and a picture of it to put somewhere.

struct KeepsakeHeading: View {
    var title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title)
            .font(RibbonType.displayMedium(22))
            .foregroundStyle(Palette.text)
            .accessibilityAddTraits(.isHeader)
    }
}

struct KeepsakeCloth: View {
    @Environment(AppModel.self) private var model
    let reading: Reading
    var safeTop: CGFloat
    var onBack: () -> Void

    var body: some View {
        let title = OriginalTitle.of(reading.bookID)
        let room = Room(id: reading.roomID, createdAt: .distantPast)
        let people = model.members(of: room)
        // A room you have left has no person's page to go to (A67).
        let linked = model.room(reading.roomID) != nil
        VStack(alignment: .leading, spacing: 0) {
            Text(title.text)
                .font(RibbonType.original(40, hebrew: title.hebrew))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityHidden(true)
                .padding(.top, safeTop + 176)
            Text(Bible.book(id: reading.bookID)?.name ?? reading.bookID)
                .font(RibbonType.displayMedium(56))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
            Text(Copy.readTogetherBy(people.map { model.person($0.personID).map { firstName($0.name) } ?? Copy.someone }))
                .font(RibbonType.ui(18))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            Text(RibbonClock.emberRange(start: reading.startedAt, end: reading.finishedAt ?? reading.startedAt))
                .font(RibbonType.ui(16))
                .foregroundStyle(BookCloth.quiet)
                .padding(.top, 2)
            HStack(spacing: 12) {
                EmberView(scale: .small, shape: EmberView.shape(of: reading.id))
                    .scaleEffect(0.8)
                    .frame(width: 44, height: 40)
                    .background(Circle().fill(BookCloth.ink))
                Text(Copy.emberKept).font(RibbonType.ui(16))
            }
            .padding(.top, 20)
            .padding(.bottom, 12)
        }
        .foregroundStyle(BookCloth.ink)
        .padding(.horizontal, PageInk.margin)
        .readableColumn()
        .cloth(BookCloth.color(reading.bookID))
        .overlay(alignment: .topLeading) {
            RoundControl(symbol: "chevron.left", label: Copy.back, tone: .cloth, action: onBack)
                .padding(.leading, PageInk.margin)
                .padding(.top, safeTop + 8)
        }
        .overlay(alignment: .topTrailing) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(Array(people.prefix(4).enumerated()), id: \.element.id) { index, member in
                    let ribbon = PersonRibbon(
                        ink: model.ribbonInk(of: member.personID, in: room),
                        letter: model.person(member.personID)?.monogram ?? "",
                        width: 48, length: safeTop + [148, 120, 136, 108][index], delay: Double(index) * 0.1)
                    if linked {
                        NavigationLink(value: PersonRoute(personID: member.personID, roomID: reading.roomID)) { ribbon }
                            .buttonStyle(.pressable)
                            .accessibilityLabel(model.person(member.personID)?.name ?? Copy.someone)
                    } else {
                        ribbon
                    }
                }
            }
            .padding(.trailing, PageInk.margin)
        }
    }
}

/// The book as a picture: its colour, the ribbons, who, and one line of it.
struct KeepsakePicture: View {
    var bookID: String
    var inks: [Ink]
    var names: [String]
    var quote: String?

    var body: some View {
        let title = OriginalTitle.of(bookID)
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            if let quote {
                Text(quote)
                    .font(.custom(RibbonType.literata, fixedSize: 19))
                    .lineSpacing(5)
                    .lineLimit(6)
                    .padding(.bottom, 24)
            }
            Text(title.text)
                .font(.custom(title.hebrew ? RibbonType.hebrewFace : RibbonType.literata, fixedSize: title.hebrew ? 30 : 22))
            Text(Bible.book(id: bookID)?.name ?? bookID)
                .font(.custom(RibbonType.literata, fixedSize: 48))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(Copy.readTogetherBy(names))
                .font(.custom("AlegreyaSans-Regular", fixedSize: 17))
                .padding(.top, 4)
        }
        .foregroundStyle(BookCloth.ink)
        .padding(28)
        .frame(width: 360, height: 450, alignment: .leading)
        .background(BookCloth.color(bookID))
        .overlay(alignment: .topTrailing) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(Array(inks.prefix(4).enumerated()), id: \.offset) { index, ink in
                    LogoRibbon().fill(ink.color).frame(width: 36, height: [128, 104, 118, 96][index])
                }
            }
            .padding(.trailing, 28)
        }
        .environment(\.colorScheme, .dark)
    }

    struct Share: View {
        @Environment(AppModel.self) private var model
        let reading: Reading
        var quote: String?
        @State private var picture: Image?

        var body: some View {
            let name = Bible.book(id: reading.bookID)?.name ?? reading.bookID
            Group {
                if let picture {
                    ShareLink(item: picture, preview: SharePreview(name, image: picture)) {
                        PlateWords(title: Copy.saveAsPicture)
                    }
                    .plated()
                } else {
                    Color.clear.frame(height: 64)
                }
            }
            .task(id: quote) { draw() }
        }

        private func draw() {
            let room = Room(id: reading.roomID, createdAt: .distantPast)
            let people = model.members(of: room)
            let renderer = ImageRenderer(content: KeepsakePicture(
                bookID: reading.bookID,
                inks: people.map { model.ribbonInk(of: $0.personID, in: room) },
                names: people.map { model.person($0.personID).map { firstName($0.name) } ?? Copy.someone },
                quote: quote))
            renderer.scale = 3
            if let image = renderer.uiImage { picture = Image(uiImage: image) }
        }
    }
}
