import SwiftUI
import RibbonCore

// The new look's pictures for what's new (A77): each a corner of the page it
// is about, made of the page's own ribbons, inks and type. Each has one
// beat, played once, and rests on how it ends.

struct NewLookVignette: View {
    let item: WhatsNewItem
    let startsAfter: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var played = false

    var body: some View {
        picture
            .frame(maxWidth: .infinity)
            .frame(height: 140)
            .accessibilityHidden(true)
            .task {
                guard !reduceMotion else { played = true; return }
                try? await Task.sleep(for: .seconds(startsAfter + 0.5))
                withAnimation(RibbonMotion.settle) { played = true }
            }
    }

    @ViewBuilder
    private var picture: some View {
        switch item {
        case .saidBack: saidBack
        case .marksLive: marksLive
        case .catchUp: catchUp
        case .readTonight: tonight
        case .listenTogether: listening
        case .onePage: onePage
        case .theirPage: theirPage
        case .scanInvite: scanInvite
        case .signingOut: signingOut
        case .takeTurns: turns
        case .givenWord: word
        case .laidRibbon: laid
        case .keepsake: keepsake
        case .whoComesIn: whoComesIn
        default: book
        }
    }

    private func hanging(_ ink: Ink, _ length: CGFloat, width: CGFloat = 18) -> some View {
        LogoRibbon().fill(ink.color).frame(width: width, height: length)
    }

    private var book: some View {
        BookCloth.color("RUT")
            .overlay(alignment: .bottomLeading) {
                Text("Ruth 2")
                    .font(.custom(RibbonType.literata, fixedSize: 32))
                    .foregroundStyle(BookCloth.ink)
                    .padding(18)
            }
            .overlay(alignment: .topTrailing) {
                HStack(alignment: .top, spacing: 6) {
                    hanging(.indigo, played ? 78 : 40)
                    hanging(.rose, 56)
                }
                .padding(.trailing, 24)
            }
            .frame(width: 250, height: 130)
            .clipShape(RoundedRectangle(cornerRadius: RibbonShape.medium, style: .continuous))
    }

    private var saidBack: some View {
        HStack(spacing: 20) {
            Text("Where you go, I will go")
                .font(.custom(RibbonType.literata, fixedSize: 18))
                .foregroundStyle(Palette.text)
                .padding(6)
                .background(Ink.rose.color.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
                .frame(width: 150)
            MeTooDisc(theirs: .rose, yours: .indigo, said: played).scaleEffect(1.8)
        }
    }

    /// Two pages at the same words: one is marked, and so the other is.
    private var marksLive: some View {
        HStack(spacing: 18) {
            markedPage(.indigo, marked: true)
            markedPage(.rose, marked: played)
        }
    }

    private func markedPage(_ whose: Ink, marked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(0..<4, id: \.self) { line in
                Capsule()
                    .fill(Palette.text.opacity(0.3))
                    .frame(width: [74, 82, 66, 48][line], height: 5)
                    .background(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Ink.indigo.color.opacity(0.7))
                            .frame(width: line == 1 && marked ? 90 : 0, height: 17)
                            .offset(x: -4)
                    }
            }
        }
        .frame(width: 82, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.top, 30)
        .frame(height: 124, alignment: .top)
        .overlay(alignment: .topTrailing) { hanging(whose, 26, width: 10).padding(.trailing, 12) }
        .overlay {
            RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
                .strokeBorder(Palette.text.opacity(0.22), lineWidth: 1)
        }
    }

    private var catchUp: some View {
        ZStack {
            ForEach(Array([Ink.ochre, .jade, .rose].enumerated()), id: \.offset) { index, ink in
                RoundedRectangle(cornerRadius: RibbonShape.small, style: .continuous)
                    .fill(ink.color)
                    .frame(width: 150, height: 92)
                    .overlay(alignment: .topLeading) {
                        Capsule().fill(BookCloth.ink.opacity(0.6)).frame(width: 84, height: 4).padding(16)
                    }
                    .offset(
                        x: CGFloat(index - 1) * 16 + (played && index == 2 ? 74 : 0),
                        y: CGFloat(index - 1) * 10)
            }
        }
    }

    private var tonight: some View {
        HStack(spacing: 16) {
            Image(systemName: "moon.stars")
                .font(.system(size: 34))
                .foregroundStyle(BookCloth.ink)
                .frame(width: 84, height: 84)
                .background(Circle().fill(Palette.text))
            HStack(alignment: .top, spacing: 6) {
                hanging(.indigo, 84)
                hanging(.rose, played ? 84 : 20)
            }
            .frame(height: 84, alignment: .top)
        }
    }

    private var listening: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(0..<4, id: \.self) { line in
                Capsule()
                    .fill(Palette.text.opacity(line == (played ? 2 : 1) ? 0.9 : 0.22))
                    .frame(width: [210, 230, 190, 214][line], height: 6)
            }
        }
        .overlay(alignment: .trailing) {
            Image(systemName: "headphones")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(BookCloth.ink)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Palette.chartreuse))
                .offset(x: 34)
        }
    }

    /// The code, and a camera's corners closing on it.
    private var scanInvite: some View {
        InviteCode(link: URL(string: "https://readribbon.app")!)
            .frame(width: 96, height: 96)
            .overlay {
                CameraCorners()
                    .stroke(Palette.chartreuse, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .padding(played ? -12 : -22)
                    .opacity(played ? 1 : 0)
            }
    }

    /// A page with your ribbon and your lines on it; then they go, and it is
    /// the way in again.
    private var signingOut: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<4, id: \.self) { line in
                Capsule()
                    .fill(line == 1 ? Ink.indigo.color : Palette.text.opacity(0.3))
                    .frame(width: [150, 128, 142, 96][line], height: 5)
            }
        }
        .opacity(played ? 0 : 1)
        .frame(width: 220, height: 128, alignment: .leading)
        .padding(.leading, 20)
        .frame(width: 220, height: 128)
        .overlay(alignment: .topTrailing) {
            hanging(.indigo, 72, width: 22)
                .offset(y: played ? -80 : 0)
                .padding(.trailing, 22)
        }
        .overlay {
            Image(systemName: "arrow.right")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(BookCloth.ink)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Palette.chartreuse))
                .scaleEffect(played ? 1 : 0.6)
                .opacity(played ? 1 : 0)
        }
        .background(PageInk.field)
        .clipShape(RoundedRectangle(cornerRadius: RibbonShape.medium, style: .continuous))
    }

    /// Somebody's page: their ribbon let down into the book's colour, and
    /// what they left under it.
    private var theirPage: some View {
        VStack(spacing: 14) {
            BookCloth.color("RUT")
                .overlay(alignment: .top) { hanging(.rose, played ? 62 : 24, width: 26) }
                .frame(height: 78)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(0..<2, id: \.self) { line in
                    HStack(spacing: 10) {
                        hanging(.rose, 16, width: 6)
                        Capsule().fill(Palette.text.opacity(0.3)).frame(width: [150, 118][line], height: 5)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
        }
        .frame(width: 220, height: 144, alignment: .top)
        .background(PageInk.field)
        .clipShape(RoundedRectangle(cornerRadius: RibbonShape.medium, style: .continuous))
    }

    /// Two pages, in two hands, moving as one.
    private var onePage: some View {
        HStack(spacing: 18) {
            ForEach([Ink.indigo, .rose], id: \.self) { ink in
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(0..<14, id: \.self) { line in
                        Capsule()
                            .fill(line == 8 ? ink.color : Palette.text.opacity(0.3))
                            .frame(width: [84, 92, 70, 88][line % 4], height: 5)
                    }
                }
                .offset(y: played ? -75 : 0)
                .padding(.top, 14)
                .frame(width: 112, height: 128, alignment: .top)
                .background(PageInk.field)
                .clipShape(RoundedRectangle(cornerRadius: RibbonShape.medium, style: .continuous))
            }
        }
    }

    /// A page in two halves: yours read, and then theirs lit.
    private var turns: some View {
        HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(0..<6, id: \.self) { line in
                    Capsule()
                        .fill(Palette.text.opacity((line > 2) == played ? 0.9 : 0.22))
                        .frame(width: [170, 188, 130, 180, 164, 110][line], height: 6)
                }
            }
            .frame(width: 188, alignment: .leading)
            VStack(spacing: 14) {
                Circle().fill(Ink.indigo.color).frame(width: 40, height: 40).opacity(played ? 0.35 : 1)
                Circle().fill(Ink.rose.color).frame(width: 40, height: 40).opacity(played ? 1 : 0.35)
            }
        }
    }

    private var word: some View {
        VStack(spacing: 2) {
            Text("חֶסֶד").font(.custom(RibbonType.hebrewFace, fixedSize: 54))
            Text("ḥesed").font(RibbonType.scriptureItalic(18))
        }
        .foregroundStyle(BookCloth.ink)
        .frame(width: 180, height: 124)
        .background(Ink.rose.color, in: RoundedRectangle(cornerRadius: RibbonShape.medium, style: .continuous))
        .scaleEffect(played ? 1 : 0.94)
    }

    private var laid: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(0..<4, id: \.self) { line in
                Capsule().fill(Palette.text.opacity(0.3)).frame(width: [230, 206, 224, 160][line], height: 5)
            }
        }
        .overlay(alignment: .trailing) {
            hanging(.indigo, 64, width: 20)
                .rotationEffect(.degrees(90))
                .offset(x: played ? 34 : 120, y: 2)
        }
        .clipped()
    }

    /// Two ribbons, and a third that waits short until it is let in.
    private var whoComesIn: some View {
        HStack(alignment: .top, spacing: 14) {
            hanging(.indigo, 104, width: 26)
            hanging(.rose, 88, width: 26)
            hanging(.jade, played ? 96 : 26, width: 26).opacity(played ? 1 : 0.45)
        }
        .frame(height: 112, alignment: .top)
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "checkmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(BookCloth.ink)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Palette.chartreuse))
                .scaleEffect(played ? 1 : 0.6)
                .opacity(played ? 1 : 0)
                .offset(x: 52, y: -4)
        }
    }

    private var keepsake: some View {
        BookCover(bookID: "JON", width: 96, height: 130)
            .overlay(alignment: .topTrailing) {
                HStack(alignment: .top, spacing: 4) {
                    hanging(.indigo, played ? 52 : 20, width: 14)
                    hanging(.rose, played ? 40 : 14, width: 14)
                }
                .padding(.trailing, 12)
            }
    }
}

/// The four corners a camera puts round what it has found.
private struct CameraCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let arm: CGFloat = 20
        var path = Path()
        for (x, y, dx, dy) in [
            (rect.minX, rect.minY, arm, arm), (rect.maxX, rect.minY, -arm, arm),
            (rect.minX, rect.maxY, arm, -arm), (rect.maxX, rect.maxY, -arm, -arm),
        ] {
            path.move(to: CGPoint(x: x + dx, y: y))
            path.addLine(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x, y: y + dy))
        }
        return path
    }
}
