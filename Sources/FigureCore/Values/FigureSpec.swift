//  WHAT: A figure as it is described: where it goes (a post's slug and a name), how wide it is, which of the four
//        layouts places it, its words (title, alt, subtitle, footer, desc), and its boxes and arrows. The same JSON a
//        call gives, a `figure draw` file holds, and a drawn figure carries in its `<metadata>`.
//  PIN:  WORDS AND STRUCTURE, NEVER COORDINATES. Nothing here is a position or a size: whoever describes a figure says
//        what is in it and how its parts relate, and the layout places every mark (`FigureLayouts`).
//  PIN:  ONE SHAPE FOR FOUR LAYOUTS. A box is a box in `flow` and `compare`, a panel of code in `code`, a lane in
//        `lanes`; each layout reads the fields it needs, so a description is small enough for a small model to write
//        whole.

import Foundation

/// How wide a figure is drawn, in CSS pixels: beside the text, in the column, or across it.
public enum FigureWidth: String, Codable, CaseIterable, Sendable {
    /// 320: floats beside the text.
    case float
    /// 440: stands in the column.
    case medium
    /// 640: the column's whole width.
    case wide

    public var pixels: Double {
        switch self {
        case .float: return 320
        case .medium: return 440
        case .wide: return 640
        }
    }

    /// How much larger a box's words are drawn than in a float.
    var scale: Double {
        switch self {
        case .float: return 1
        case .medium: return 1.1
        case .wide: return 1.2
        }
    }
}

/// Which layout places a figure.
public enum FigureLayout: String, Codable, CaseIterable, Sendable {
    /// Boxes in rows, top to bottom, joined by arrows.
    case flow
    /// Columns side by side, one per `group`, their boxes level with each other.
    case compare
    /// Panels of code, side by side: each box's `lines`.
    case code
    /// A timeline: each box is a lane, its `bars` run from `start` to `end`.
    case lanes
}

/// How a box, a panel or a bar is outlined.
public enum FigureTone: String, Codable, CaseIterable, Sendable {
    /// Ink: an ordinary part.
    case plain
    /// Gold: the part the figure is about.
    case accent
    /// Green: what comes out.
    case result
    /// Red: what goes wrong.
    case alert
    /// Dashed: optional, outside, or not yet there.
    case quiet
}

/// How two boxes are joined.
public enum FigureArrowKind: String, Codable, CaseIterable, Sendable {
    /// A solid line with a head.
    case arrow
    /// A dashed gold line with a head: reached, not owned.
    case dashed
    /// A line with no head: holds, contains.
    case line
    /// No line: `≈` between two boxes side by side.
    case same
}

/// One run on a lane's timeline.
public struct FigureBar: Codable, Equatable, Sendable {
    public var label: String
    /// Where it starts and ends, 0 to 100 across the timeline.
    public var start: Int
    public var end: Int
    public var tone: FigureTone?

    public init(label: String, start: Int, end: Int, tone: FigureTone? = nil) {
        self.label = label; self.start = start; self.end = end; self.tone = tone
    }
}

/// One box: a step in `flow`, a cell in `compare`, a panel in `code`, a lane in `lanes`.
public struct FigureBox: Codable, Equatable, Sendable {
    /// A short word arrows name it by; `b1`, `b2`, … in order when left out.
    public var id: String?
    /// Its name, drawn in small capitals (as written for a lane).
    public var label: String?
    /// One line of plain words under the name.
    public var note: String?
    /// One line of code under the name, in monospace.
    public var code: String?
    /// `flow`: the row it sits in; boxes that share a row sit side by side.
    public var row: Int?
    /// `compare`: the heading of the column it sits in.
    public var group: String?
    public var tone: FigureTone?
    /// `code`: the panel's lines.
    public var lines: [String]?
    /// `lanes`: the lane's runs.
    public var bars: [FigureBar]?

    public init(id: String? = nil, label: String? = nil, note: String? = nil, code: String? = nil, row: Int? = nil, group: String? = nil,
                tone: FigureTone? = nil, lines: [String]? = nil, bars: [FigureBar]? = nil) {
        self.id = id; self.label = label; self.note = note; self.code = code; self.row = row; self.group = group
        self.tone = tone; self.lines = lines; self.bars = bars
    }
}

/// One join between two boxes; in `lanes`, one moment marked across every lane.
public struct FigureArrow: Codable, Equatable, Sendable {
    /// The ids of the boxes it runs between.
    public var from: String?
    public var to: String?
    /// A few words beside it.
    public var label: String?
    public var kind: FigureArrowKind?
    /// `lanes`: where the moment stands, 0 to 100 across the timeline.
    public var at: Int?

    public init(from: String? = nil, to: String? = nil, label: String? = nil, kind: FigureArrowKind? = nil, at: Int? = nil) {
        self.from = from; self.to = to; self.label = label; self.kind = kind; self.at = at
    }
}

/// A figure, described whole.
public struct FigureSpec: Codable, Equatable, Sendable {
    /// The post it belongs to: its folder under `public/blog-assets/`.
    public var slug: String
    /// Its file's name, in kebab case, without its number.
    public var name: String
    public var width: FigureWidth
    public var layout: FigureLayout
    /// The line at its head, in serif italic.
    public var title: String
    /// What it shows, for a reader who cannot see it: the picture's `aria-label` and the Markdown's alt.
    public var alt: String
    /// One grey line under the title.
    public var subtitle: String?
    /// One or two serif lines at its foot; a line break in it is kept.
    public var footer: String?
    /// A longer description, kept in the file's `<desc>`; the alt when left out.
    public var desc: String?
    public var boxes: [FigureBox]
    public var arrows: [FigureArrow]?

    public init(slug: String, name: String, width: FigureWidth = .float, layout: FigureLayout, title: String, alt: String, subtitle: String? = nil,
                footer: String? = nil, desc: String? = nil, boxes: [FigureBox], arrows: [FigureArrow]? = nil) {
        self.slug = slug; self.name = name; self.width = width; self.layout = layout; self.title = title; self.alt = alt
        self.subtitle = subtitle; self.footer = footer; self.desc = desc; self.boxes = boxes; self.arrows = arrows
    }

    /// As it is kept in a figure's `<metadata>` and printed by `read`: keys sorted, so the same figure is the same text.
    public func json(pretty: Bool = false) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = pretty ? [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted] : [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }
}

/// A figure as a call or a file gives it, before it is held to anything: every field may be missing.
public struct FigureDraft: Codable, Equatable, Sendable {
    public var slug: String?
    public var name: String?
    public var width: FigureWidth?
    public var layout: FigureLayout?
    public var title: String?
    public var alt: String?
    public var subtitle: String?
    public var footer: String?
    public var desc: String?
    public var boxes: [FigureBox]?
    public var arrows: [FigureArrow]?
    /// True draws over the figure of the same name.
    public var replace: Bool?

    public init(slug: String? = nil, name: String? = nil, width: FigureWidth? = nil, layout: FigureLayout? = nil, title: String? = nil,
                alt: String? = nil, subtitle: String? = nil, footer: String? = nil, desc: String? = nil, boxes: [FigureBox]? = nil,
                arrows: [FigureArrow]? = nil, replace: Bool? = nil) {
        self.slug = slug; self.name = name; self.width = width; self.layout = layout; self.title = title; self.alt = alt
        self.subtitle = subtitle; self.footer = footer; self.desc = desc; self.boxes = boxes; self.arrows = arrows; self.replace = replace
    }

    /// The figure it describes, or the fields it still needs, said once.
    public func spec() throws -> FigureSpec {
        var missing: [String] = []
        func said(_ text: String?) -> String? {
            guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return text
        }
        if said(slug) == nil { missing.append("`slug` (the post's slug)") }
        if said(name) == nil { missing.append("`name` (the file's name, like path-of-a-send)") }
        if layout == nil { missing.append("`layout` (\(FigureLayout.allCases.map(\.rawValue).joined(separator: ", ")))") }
        if said(title) == nil { missing.append("`title`") }
        if said(alt) == nil { missing.append("`alt` (what the figure shows, in a sentence)") }
        if (boxes ?? []).isEmpty { missing.append("`boxes`") }
        guard missing.isEmpty, let slug = said(slug), let name = said(name), let layout, let title = said(title), let alt = said(alt), let boxes else {
            throw FigureError.input("A figure needs \(missing.joined(separator: ", ")): give \(missing.count == 1 ? "it" : "them") and draw again.")
        }
        return FigureSpec(slug: slug, name: name, width: width ?? .float, layout: layout, title: title, alt: alt, subtitle: said(subtitle),
                          footer: said(footer), desc: said(desc), boxes: boxes, arrows: arrows)
    }
}
