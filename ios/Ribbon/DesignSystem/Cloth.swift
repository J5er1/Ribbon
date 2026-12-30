import SwiftUI
import RibbonCore

// Cloth (I48) — the new look's one big idea. A Bible's own colour fills the
// top of a screen, as its cover would, and the page begins under it. The
// lower edge of a cloth is the logo's own wave, and everything that hangs
// from the top of it is a ribbon with the logo's own tail.
//
// Every book has a colour, and always the same one, so that a book is known
// by its colour before its name is read.

enum BookCloth {
    /// What is written on a cloth, and what is written on it quietly.
    static let ink = Color(hex: "14120D")
    static let quiet = Color(hex: "14120D").opacity(0.72)

    /// The books whose colour was chosen by hand.
    private static let chosen: [String: String] = [
        "RUT": "E8DBB9", "JON": "A9CDCB", "PHP": "CDC2DE",
        "MRK": "E3B9A0", "JHN": "B9C7E3", "PSA": "D9C48E",
    ]
    /// The rest take turns through these, no two neighbours alike.
    private static let turns = [
        "E8DBB9", "A9CDCB", "CDC2DE", "E3B9A0", "B9C7E3", "D9C48E", "C3D3AE", "E2BFC4",
    ]
    private static let all: [String: String] = {
        var dyed: [String: String] = [:]
        var turn = 0
        for (index, book) in Bible.books.enumerated() {
            if let hex = chosen[book.id] {
                dyed[book.id] = hex
                continue
            }
            let before = index > 0 ? dyed[Bible.books[index - 1].id] : nil
            let after = index + 1 < Bible.books.count ? chosen[Bible.books[index + 1].id] : nil
            while turns[turn % turns.count] == before || turns[turn % turns.count] == after { turn += 1 }
            dyed[book.id] = turns[turn % turns.count]
            turn += 1
        }
        return dyed
    }()

    static func hex(_ bookID: String) -> String { all[bookID] ?? turns[0] }
    static func color(_ bookID: String) -> Color { Color(hex: hex(bookID)) }

    /// A book nobody has opened yet stands on the shelf closed: its
    /// section's ink, nearly all of it still in the dark.
    static func closed(_ section: BibleSection, _ index: Int) -> Color {
        let ink: Ink = switch section {
        case .law: .ochre
        case .history: .clay
        case .poetry: .plum
        case .prophets: .sky
        case .gospels: .moss
        case .letters: .iris
        }
        return mix(ink.darkHex, "0B0B0A", 0.72 - Double(index % 3) * 0.05)
    }

    /// `a` with `share` of `b` in it.
    static func mix(_ a: String, _ b: String, _ share: Double) -> Color {
        func parts(_ hex: String) -> [Double] {
            var value: UInt64 = 0
            Scanner(string: hex).scanHexInt64(&value)
            return [16, 8, 0].map { Double((value >> $0) & 0xFF) / 255 }
        }
        let from = parts(a), to = parts(b)
        let out = zip(from, to).map { $0 * (1 - share) + $1 * share }
        return Color(.sRGB, red: out[0], green: out[1], blue: out[2], opacity: 1)
    }
}

/// Each book's own name, in the language it was written in.
enum OriginalTitle {
    static func of(_ bookID: String) -> (text: String, hebrew: Bool) {
        if let text = hebrew[bookID] { return (text, true) }
        return (greek[bookID] ?? "", false)
    }

    private static let hebrew: [String: String] = [
        "GEN": "בְּרֵאשִׁית", "EXO": "שְׁמוֹת", "LEV": "וַיִּקְרָא", "NUM": "בְּמִדְבַּר", "DEU": "דְּבָרִים",
        "JOS": "יְהוֹשֻׁעַ", "JDG": "שׁוֹפְטִים", "RUT": "רוּת", "1SA": "שְׁמוּאֵל א", "2SA": "שְׁמוּאֵל ב",
        "1KI": "מְלָכִים א", "2KI": "מְלָכִים ב", "1CH": "דִּבְרֵי הַיָּמִים א", "2CH": "דִּבְרֵי הַיָּמִים ב",
        "EZR": "עֶזְרָא", "NEH": "נְחֶמְיָה", "EST": "אֶסְתֵּר", "JOB": "אִיּוֹב", "PSA": "תְּהִלִּים",
        "PRO": "מִשְׁלֵי", "ECC": "קֹהֶלֶת", "SNG": "שִׁיר הַשִּׁירִים", "ISA": "יְשַׁעְיָהוּ", "JER": "יִרְמְיָהוּ",
        "LAM": "אֵיכָה", "EZK": "יְחֶזְקֵאל", "DAN": "דָּנִיֵּאל", "HOS": "הוֹשֵׁעַ", "JOL": "יוֹאֵל",
        "AMO": "עָמוֹס", "OBA": "עֹבַדְיָה", "JON": "יוֹנָה", "MIC": "מִיכָה", "NAM": "נַחוּם",
        "HAB": "חֲבַקּוּק", "ZEP": "צְפַנְיָה", "HAG": "חַגַּי", "ZEC": "זְכַרְיָה", "MAL": "מַלְאָכִי",
    ]
    private static let greek: [String: String] = [
        "MAT": "Κατὰ Μαθθαῖον", "MRK": "Κατὰ Μᾶρκον", "LUK": "Κατὰ Λουκᾶν", "JHN": "Κατὰ Ἰωάννην",
        "ACT": "Πράξεις", "ROM": "Πρὸς Ῥωμαίους", "1CO": "Πρὸς Κορινθίους αʹ", "2CO": "Πρὸς Κορινθίους βʹ",
        "GAL": "Πρὸς Γαλάτας", "EPH": "Πρὸς Ἐφεσίους", "PHP": "Πρὸς Φιλιππησίους", "COL": "Πρὸς Κολοσσαεῖς",
        "1TH": "Πρὸς Θεσσαλονικεῖς αʹ", "2TH": "Πρὸς Θεσσαλονικεῖς βʹ", "1TI": "Πρὸς Τιμόθεον αʹ",
        "2TI": "Πρὸς Τιμόθεον βʹ", "TIT": "Πρὸς Τίτον", "PHM": "Πρὸς Φιλήμονα", "HEB": "Πρὸς Ἑβραίους",
        "JAS": "Ἰακώβου", "1PE": "Πέτρου αʹ", "2PE": "Πέτρου βʹ", "1JN": "Ἰωάννου αʹ", "2JN": "Ἰωάννου βʹ",
        "3JN": "Ἰωάννου γʹ", "JUD": "Ἰούδα", "REV": "Ἀποκάλυψις",
    ]
}

/// A cloth's outline: square at the top, and along the bottom the logo's
/// wave, high on the right and low on the left, with its rounded corners.
struct ClothShape: Shape {
    /// How deep the wave is.
    static let wave: CGFloat = 32

    func path(in rect: CGRect) -> Path {
        let top = rect.maxY - Self.wave
        let sx = rect.width / 390
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: top + y) }
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: at(390, 2))
        path.addCurve(to: at(372, 11), control1: at(390, 9), control2: at(384, 11))
        path.addCurve(to: at(34, 32), control1: at(262, 11), control2: at(178, 32))
        path.addCurve(to: at(0, 12), control1: at(10, 32), control2: at(0, 26))
        path.closeSubpath()
        return path
    }
}

extension View {
    /// Laid on a cloth: the colour from above the top of the screen, however
    /// far the page is pulled down, to the wave under this view.
    func cloth(_ color: Color) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, ClothShape.wave)
            .background {
                ClothShape()
                    .fill(color)
                    .padding(.top, -900)
                    .animation(RibbonMotion.settle, value: color)
            }
    }
}

// MARK: - The logo's ribbon

/// A ribbon as the logo draws one: sides that are never quite straight, and
/// a rounded, uneven swallowtail.
struct LogoRibbon: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let tail = min(w * 0.64, rect.height)
        let body = rect.height - tail
        func side(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x / 100 * w, y: rect.minY + y / 100 * body)
        }
        func end(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x / 100 * w, y: rect.minY + body + y / 64 * tail)
        }
        var path = Path()
        path.move(to: side(0, 0))
        path.addLine(to: side(100, 0))
        path.addCurve(to: side(97, 45), control1: side(100, 22), control2: side(99, 32))
        path.addCurve(to: side(100, 100), control1: side(93, 66), control2: side(95, 84))
        path.addCurve(to: end(95.5, 60), control1: end(100, 26), control2: end(98.5, 46))
        path.addQuadCurve(to: end(91, 60), control: end(93.3, 64.5))
        path.addLine(to: end(73, 25))
        path.addQuadCurve(to: end(35, 14.6), control: end(60, -1.8))
        path.addLine(to: end(4.5, 35.3))
        path.addQuadCurve(to: end(0.8, 33), control: end(0.4, 37.6))
        path.addQuadCurve(to: end(0, 0), control: end(1.6, 20))
        path.addCurve(to: side(3, 55), control1: side(0, 78), control2: side(1, 68))
        path.addCurve(to: side(0, 0), control1: side(7, 34), control2: side(5, 16))
        path.closeSubpath()
        return path
    }
}

/// Somebody's ribbon, hanging: their colour, and near the tail their
/// initial, so that nobody is only a colour. It falls out of the top edge
/// when it first appears, and comes to rest.
struct PersonRibbon: View {
    var ink: Ink
    var letter: String = ""
    var width: CGFloat = 30
    var length: CGFloat = 96
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fallen = false

    var body: some View {
        LogoRibbon()
            .fill(ink.color)
            .overlay(alignment: .bottom) {
                if !letter.isEmpty {
                    Text(letter)
                        .font(.custom(width > 44 ? RibbonType.literata : "AlegreyaSans-Medium", fixedSize: width * 0.5))
                        .foregroundStyle(BookCloth.ink)
                        .padding(.bottom, width * 0.62)
                }
            }
            .frame(width: width, height: length)
            .scaleEffect(x: 1, y: fallen || reduceMotion ? 1 : 0.001, anchor: .top)
            .opacity(fallen ? 1 : 0)
            .ribbonSwing(fallen, amplitude: 3, delay: delay + 0.2)
            .onAppear {
                withAnimation((reduceMotion ? RibbonMotion.arrive : RibbonMotion.dropped).delay(delay)) { fallen = true }
            }
            .animation(RibbonMotion.settle, value: ink)
            .accessibilityHidden(true)
    }
}

/// A book standing with its front to you: its colour, the shade of its
/// spine, and its own name on it.
struct BookCover: View {
    var bookID: String
    var width: CGFloat = 116
    var height: CGFloat = 164
    var ribbon: Ink?

    var body: some View {
        let title = OriginalTitle.of(bookID)
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 4, bottomLeadingRadius: 4,
            bottomTrailingRadius: 12, topTrailingRadius: 12, style: .continuous)
        shape
            .fill(BookCloth.color(bookID))
            .overlay(alignment: .leading) {
                Rectangle().fill(BookCloth.ink.opacity(0.14)).frame(width: 6)
            }
            .overlay {
                VStack(spacing: 6) {
                    Text(title.text)
                        .font(.custom(title.hebrew ? RibbonType.hebrewFace : RibbonType.literata, fixedSize: title.hebrew ? 32 : 20))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.5)
                    if height > 130 {
                        Text(Bible.book(id: bookID)?.name ?? "")
                            .font(.custom("AlegreyaSans-Regular", fixedSize: 14))
                            .opacity(0.8)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                }
                .foregroundStyle(BookCloth.ink)
                .padding(.leading, 12)
                .padding(.trailing, 8)
                .padding(.top, ribbon == nil ? 0 : 24)
            }
            .clipShape(shape)
            .overlay(alignment: .topLeading) {
                if let ribbon {
                    PersonRibbon(ink: ribbon, width: 13, length: 54, delay: 0.1)
                        .offset(x: 20, y: -6)
                }
            }
            .frame(width: width, height: height)
            .accessibilityHidden(true)
    }
}
