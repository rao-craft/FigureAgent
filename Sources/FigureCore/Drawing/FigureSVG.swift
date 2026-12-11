//  WHAT: A placed figure written as one SVG: the card, the title and subtitle, the marks, the footer; the picture's
//        role, label, `<title>` and `<desc>` for a reader who cannot see it; and the description it was drawn from, as
//        JSON in `<metadata>`, so `read` gives it back and `draw` makes it again.
//  PIN:  LIGHT ONLY. A page that shows the figure in the dark inverts it; a figure that drew its own dark colours
//        would be inverted twice. Every colour is one of `FigurePalette`'s.
//  PIN:  A TENTH OF A PIXEL. Every number is written to one decimal, so the same description is the same file.

import Foundation

/// The colours a figure is drawn in.
public enum FigurePalette {
    public static let paper = "#FDFBF4"
    public static let edge = "#E6DFD2"
    public static let box = "#FEFEFB"
    public static let soft = "#EFE9DC"
    public static let ink = "#14140E"
    public static let muted = "#78766E"
    public static let gold = "#AE9060"
    public static let green = "#46965A"
    public static let red = "#C83C3C"
    public static let deepRed = "#B32D2D"

    public static let all: Set<String> = [paper, edge, box, soft, ink, muted, gold, green, red, deepRed]
}

public enum FigureSVG {
    /// The element a figure's description is kept in.
    static let metadataID = "figure-spec"

    /// A number to a tenth, with no trailing zero.
    static func number(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        return String(format: "%.1f", rounded)
    }

    /// Text made safe between tags and inside a quoted attribute.
    static func escaped(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            case "'": out += "&#x27;"
            default: out.append(character)
            }
        }
        return out
    }

    /// The figure as a file's text.
    public static func svg(_ scene: FigureScene, spec: FigureSpec) -> String {
        let width = number(scene.width), height = number(scene.height)
        var lines: [String] = []
        lines.append(#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \#(width) \#(height)" width="\#(width)" height="\#(height)" role="img" aria-label="\#(escaped(spec.alt))" xml:space="preserve">"#)
        lines.append("<title>\(escaped(spec.title))</title>")
        lines.append("<desc>\(escaped(spec.desc ?? spec.alt))</desc>")
        lines.append(#"<metadata id="\#(metadataID)">\#(escaped(spec.json()))</metadata>"#)
        lines.append("<style>")
        lines.append(FigureFace.allCases.map { face in
            ".\(face.css){font-family:\(face.stack)\(face == .mono ? ";white-space:pre" : "")}"
        }.joined(separator: " "))
        lines.append("</style>")
        lines.append(#"<rect x="0" y="0" width="\#(width)" height="\#(height)" rx="16" fill="\#(FigurePalette.paper)" stroke="\#(FigurePalette.edge)" stroke-width="1.2"/>"#)
        for stroke in scene.strokes where stroke.layer == .under { lines.append(element(stroke)) }
        for box in scene.boxes {
            lines.append(element(box))
            for text in scene.texts where text.owner == box.id { lines.append(element(text)) }
        }
        for stroke in scene.strokes where stroke.layer == .over { lines.append(element(stroke)) }
        for text in scene.texts where text.owner == nil { lines.append(element(text)) }
        lines.append("")
        lines.append("</svg>")
        return lines.joined(separator: "\n") + "\n"
    }

    static func element(_ box: FigureBoxMark) -> String {
        let rect = box.rect
        var text = #"<rect x="\#(number(rect.x))" y="\#(number(rect.y))" width="\#(number(rect.width))" height="\#(number(rect.height))" rx="\#(number(box.radius))" fill="\#(box.fill)" stroke="\#(box.stroke)" stroke-width="\#(number(box.strokeWidth))""#
        if let dash = box.dash { text += #" stroke-dasharray="\#(dash)""# }
        return text + "/>"
    }

    static func element(_ mark: FigureTextMark) -> String {
        let style = mark.style
        var text = #"<text class="\#(style.face.css)" x="\#(number(mark.x))" y="\#(number(mark.y))" font-size="\#(number(style.size))" fill="\#(mark.fill)" text-anchor="\#(mark.anchor.rawValue)""#
        if style.bold { text += #" font-weight="700""# }
        if style.italic { text += #" font-style="italic""# }
        if style.spacing != 0 { text += #" letter-spacing="\#(spacing(style.spacing))em""# }
        if let opacity = mark.opacity { text += #" opacity="\#(spacing(opacity))""# }
        return text + ">\(escaped(mark.text))</text>"
    }

    static func element(_ stroke: FigureStrokeMark) -> String {
        var text: String
        if let line = stroke.line {
            text = #"<line x1="\#(number(line.from.x))" y1="\#(number(line.from.y))" x2="\#(number(line.to.x))" y2="\#(number(line.to.y))""#
        } else {
            text = #"<path d="\#(stroke.path ?? "")" fill="\#(stroke.fill ?? "none")""#
        }
        if let colour = stroke.stroke { text += #" stroke="\#(colour)" stroke-width="\#(number(stroke.strokeWidth))""# }
        if let dash = stroke.dash { text += #" stroke-dasharray="\#(dash)""# }
        if let opacity = stroke.opacity { text += #" opacity="\#(spacing(opacity))""# }
        return text + "/>"
    }

    /// A small number to two decimals, with no trailing zeros: letter spacing and opacity.
    static func spacing(_ value: Double) -> String {
        var text = String(format: "%.2f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }
}
