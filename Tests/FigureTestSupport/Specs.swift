import FigureCore
import Foundation

/// Descriptions the tests draw, one for each layout, and a site folder to draw them in. Every word is made up here.
public enum Specs {
    /// A folder of its own with a `public/` in it, as a site has.
    public static func site() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("figure-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: url.appendingPathComponent("public"), withIntermediateDirectories: true)
        return url.resolvingSymlinksInPath()
    }

    public static let flow = FigureDraft(
        slug: "tidewater", name: "path-of-a-bell", layout: .flow, title: "The Path of a Bell",
        alt: "A bell is rung, heard at the harbor wall, and counted into the tide table", subtitle: "from one pull to a number",
        footer: "one bell, one count", boxes: [
            FigureBox(id: "ring", code: "bell.ring(tide)", tone: .quiet),
            FigureBox(id: "wall", label: "Harbor wall", note: "where it is heard"),
            FigureBox(id: "before", label: "Before", note: "the keeper", row: 3, tone: .quiet),
            FigureBox(id: "count", label: "Count", note: "your function", row: 3, tone: .accent),
            FigureBox(id: "after", label: "After", note: "the ledger", row: 3, tone: .quiet),
            FigureBox(id: "table", label: "Tide table", note: "what the town reads", tone: .result),
        ], arrows: [
            FigureArrow(from: "ring", to: "wall"), FigureArrow(from: "wall", to: "count"), FigureArrow(from: "before", to: "count"),
            FigureArrow(from: "count", to: "after"), FigureArrow(from: "count", to: "table", label: "always"),
        ])

    public static let compare = FigureDraft(
        slug: "tidewater", name: "bell-and-lamp", layout: .compare, title: "The Same Shape, Twice",
        alt: "A bell and a lamp each take a signal through a keeper to the town", boxes: [
            FigureBox(id: "pull", label: "Pull", note: "the rope", group: "Bell"),
            FigureBox(id: "ring", label: "Ring", note: "one keeper", group: "Bell", tone: .accent),
            FigureBox(id: "heard", label: "Heard", note: "by the town", group: "Bell", tone: .result),
            FigureBox(id: "spark", label: "Spark", note: "the flint", group: "Lamp"),
            FigureBox(id: "burn", label: "Burn", note: "one keeper", group: "Lamp", tone: .accent),
            FigureBox(id: "seen", label: "Seen", note: "by the ships", group: "Lamp", tone: .result),
        ], arrows: [
            FigureArrow(from: "pull", to: "ring"), FigureArrow(from: "ring", to: "heard"), FigureArrow(from: "spark", to: "burn"),
            FigureArrow(from: "burn", to: "seen"), FigureArrow(from: "pull", to: "spark", kind: .same), FigureArrow(from: "ring", to: "burn", kind: .same),
        ])

    public static let code = FigureDraft(
        slug: "tidewater", name: "two-spellings", layout: .code, title: "Thirteen Lines, Then Three",
        alt: "A bell set up by hand in thirteen lines beside the same bell declared in three", footer: "built by hand —\nor said once", boxes: [
            FigureBox(id: "hand", label: "By hand", lines: ["let bell = Bell()", "bell.rope = Rope(length: 9)", "// the keeper pulls it", "tower.add(bell)", "bell.onRing { count() }"]),
            FigureBox(id: "said", label: "Declared", note: "bells within towers", tone: .accent, lines: ["Bell(\"Harbor\")", "  .rope(9)", "  .onRing { count() }"]),
        ])

    public static let lanes = FigureDraft(
        slug: "tidewater", name: "two-tides", width: .wide, layout: .lanes, title: "A Second Tide, While One Is In",
        alt: "Three lanes: the second tide replaces the first, is ignored, or waits beside it", boxes: [
            FigureBox(label: ".replace", note: "the first goes out at once", bars: [FigureBar(label: "tide A", start: 0, end: 40), FigureBar(label: "tide B", start: 40, end: 95, tone: .result)]),
            FigureBox(label: ".ignore", note: "the second is not counted", bars: [FigureBar(label: "tide A", start: 0, end: 80), FigureBar(label: "ignored", start: 40, end: 72, tone: .quiet)]),
            FigureBox(label: ".beside", note: "both are counted", bars: [FigureBar(label: "tide A", start: 0, end: 70), FigureBar(label: "tide B", start: 40, end: 95, tone: .result)]),
        ], arrows: [FigureArrow(label: "second tide", at: 40)])

    public static let all: [(name: String, draft: FigureDraft)] = [("flow", flow), ("compare", compare), ("code", code), ("lanes", lanes)]

    /// A figure as one drawn by hand reads: the family's skeleton, no description in it.
    public static func byHand(width: Int = 320, height: Int = 120, extra: String = "") -> String {
        """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \(width) \(height)" width="\(width)" height="\(height)" role="img" aria-label="A bell" xml:space="preserve">
        <title>A Bell</title>
        <desc>One bell, drawn by hand.</desc>
        <style>
        .s{font-family:-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', Arial, sans-serif} .r{font-family:ui-serif, 'New York', Georgia, 'Times New Roman', serif} .m{font-family:ui-monospace, 'SF Mono', Menlo, Consolas, monospace;white-space:pre}
        </style>
        <rect x="0" y="0" width="\(width)" height="\(height)" rx="16" fill="#FDFBF4" stroke="#E6DFD2" stroke-width="1.2"/>
        <text class="r" x="160" y="30" font-size="15.5" fill="#14140E" text-anchor="middle" font-style="italic" opacity="0.9">A Bell</text>
        \(extra)
        </svg>
        """
    }
}
