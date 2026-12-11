//  WHAT: A figure's file read back: whether it is well-formed, what it says it is (size, role, label, title, desc),
//        the description it carries in `<metadata>` when figure drew it, and every run of words with where and how it is
//        set, so it can be measured again. Also what is wrong with it (`findings`), one sentence each.
//  PIN:  ANY FIGURE OF THE FAMILY, NOT ONLY ITS OWN. A figure drawn by hand in the same skeleton is read and measured
//        the same way; it only carries no description, so `read` cannot give one back.
//  PIN:  MEASURED, NOT LOOKED AT. Nothing here sees the picture: the checks are the ones a ruler can make (words inside
//        the card, a size that matches its viewBox, colours of the palette, the words a screen reader needs).

import Foundation

public struct FigureFile: Sendable {
    /// One `<text>` as the file sets it.
    public struct Words: Sendable, Equatable {
        public var text: String
        public var x: Double
        public var y: Double
        public var face: FigureFace?
        public var size: Double?
        public var anchor: FigureAnchor
        public var bold: Bool
        public var italic: Bool
        public var spacing: Double
        /// Whether it holds `<tspan>`s, which place their own words: it is not measured.
        public var spans: Bool

        /// The room it takes; nil when its face or size is not said, or it holds spans.
        public var bounds: FigureRect? {
            guard let face, let size, !spans else { return nil }
            return FigureTextMark(text: text, x: x, y: y, style: FigureStyle(face, size, bold: bold, italic: italic, spacing: spacing), anchor: anchor,
                                  fill: "", opacity: nil, owner: nil, what: "").bounds
        }
    }

    public var width: Double?
    public var height: Double?
    public var viewBox: [Double]?
    public var role: String?
    public var label: String?
    public var title: String?
    public var desc: String?
    /// The description it was drawn from; nil for a figure drawn by hand.
    public var spec: FigureSpec?
    /// Whether it carries a `<metadata>` that should have held one.
    public var carriesMetadata = false
    public var words: [Words] = []
    /// Every `#rrggbb` it fills or strokes with, upper-cased.
    public var colours: Set<String> = []

    /// The file read; a file that is not well-formed XML, or not an SVG, is refused with where it breaks.
    public static func read(_ data: Data, named name: String) throws -> FigureFile {
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else {
            let error = parser.parserError.map { " (\($0.localizedDescription))" } ?? ""
            throw FigureError.input("\(name) is not well-formed XML at line \(parser.lineNumber)\(error): open it and close the tag that is left open, or draw it again.")
        }
        guard reader.sawRoot else { throw FigureError.input("\(name) is not an SVG: its root is not `<svg>`.") }
        return reader.file
    }

    /// The size it is drawn at: its width and height, or its viewBox's when it says only that.
    public var size: (width: Double, height: Double)? {
        if let width, let height { return (width, height) }
        if let viewBox, viewBox.count == 4 { return (viewBox[2], viewBox[3]) }
        return nil
    }

    /// Every way the file falls short of a figure, one sentence each; empty when it is sound.
    /// A figure drawn by hand is held to what any picture on a page owes its reader (a role, a name, a size, its words
    /// inside it); one figure drew is held to the family's colours as well.
    public func findings() -> [String] {
        var findings: [String] = []
        if role != "img" { findings.append("its root has no role=\"img\", so a screen reader does not read it as one picture") }
        let named = [label, title].contains { !($0 ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if !named { findings.append("it has no aria-label and no <title>: say what it shows") }
        guard let size else {
            findings.append("its root says no size: give it a viewBox")
            return findings
        }
        if let width, let height, let viewBox, viewBox.count == 4, abs(viewBox[2] - width) > 0.5 || abs(viewBox[3] - height) > 0.5 {
            findings.append("its viewBox (\(FigureSVG.number(viewBox[2]))×\(FigureSVG.number(viewBox[3]))) is not its size (\(FigureSVG.number(width))×\(FigureSVG.number(height)))")
        }
        if carriesMetadata, spec == nil { findings.append("its <metadata> does not read as a figure's description, so `read` cannot give it back") }
        let card = FigureRect(x: 0, y: 0, width: size.width, height: size.height)
        for run in words {
            guard let bounds = run.bounds, !run.text.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            if !card.contains(bounds) {
                let over = max(bounds.maxX - card.maxX, card.minX - bounds.minX, bounds.maxY - card.maxY, card.minY - bounds.minY)
                findings.append("\"\(Self.shown(run.text))\" runs \(FigureSVG.number(over)) px outside the picture")
            }
        }
        if carriesMetadata {
            let strange = colours.subtracting(FigurePalette.all).sorted()
            if !strange.isEmpty { findings.append("it uses \(strange.joined(separator: ", ")), outside the figures' colours: a page in the dark inverts every colour, so keep to the palette") }
        }
        return findings
    }

    static func shown(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        return trimmed.count > 40 ? String(trimmed.prefix(37)) + "…" : trimmed
    }

    // MARK: - The reader

    private final class Reader: NSObject, XMLParserDelegate {
        var file = FigureFile()
        var sawRoot = false
        private var depth = 0
        private var capturing: String?
        private var captured = ""
        private var run: Words?
        private var textDepth = 0

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]) {
            depth += 1
            if depth == 1 {
                sawRoot = name == "svg"
                file.width = attributes["width"].flatMap(Self.length)
                file.height = attributes["height"].flatMap(Self.length)
                file.viewBox = attributes["viewBox"].map { $0.split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) } }
                file.role = attributes["role"]
                file.label = attributes["aria-label"]
            }
            for key in ["fill", "stroke"] {
                if let value = attributes[key], value.hasPrefix("#"), value.count == 7 { file.colours.insert(value.uppercased()) }
            }
            switch name {
            case "title" where depth == 2, "desc" where depth == 2:
                capturing = name
                captured = ""
            case "metadata" where depth == 2:
                capturing = name
                captured = ""
                file.carriesMetadata = attributes["id"] == FigureSVG.metadataID
            case "text":
                textDepth = depth
                let classes = (attributes["class"] ?? "").split(separator: " ").map(String.init)
                run = Words(text: "", x: attributes["x"].flatMap(Self.length) ?? 0, y: attributes["y"].flatMap(Self.length) ?? 0,
                            face: classes.compactMap(FigureFace.init(css:)).first, size: attributes["font-size"].flatMap(Self.length),
                            anchor: FigureAnchor(rawValue: attributes["text-anchor"] ?? "start") ?? .start,
                            bold: ["700", "600", "800", "bold"].contains(attributes["font-weight"] ?? ""), italic: attributes["font-style"] == "italic",
                            spacing: Self.em(attributes["letter-spacing"]), spans: false)
            case "tspan":
                run?.spans = true
            default:
                break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if capturing != nil { captured += string }
            if run != nil { run?.text += string }
        }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            defer { depth -= 1 }
            if let capturing, capturing == name, depth == 2 {
                switch name {
                case "title": file.title = captured
                case "desc": file.desc = captured
                default:
                    if file.carriesMetadata { file.spec = try? JSONDecoder().decode(FigureSpec.self, from: Data(captured.utf8)) }
                }
                self.capturing = nil
            }
            if name == "text", depth == textDepth, let finished = run {
                file.words.append(finished)
                run = nil
            }
        }

        /// A length in user units: `12`, `12.5`, `12px`.
        static func length(_ text: String) -> Double? {
            Double(text.hasSuffix("px") ? String(text.dropLast(2)) : text)
        }

        /// A letter spacing in em: `0.08em`; anything else is none.
        static func em(_ text: String?) -> Double {
            guard let text, text.hasSuffix("em") else { return 0 }
            return Double(text.dropLast(2)) ?? 0
        }
    }
}
