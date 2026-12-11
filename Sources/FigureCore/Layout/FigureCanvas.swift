//  WHAT: The part of a figure every layout shares: the card's width, the title and subtitle at its head, the footer
//        at its foot, and the height that follows from what the layout placed between them. Also the words every
//        refusal about a run that does not fit is said in.
//  PIN:  THE SKELETON IS FIXED. Title in serif italic at 30, subtitle in grey at 47, the layout's marks from 62 (50
//        with no subtitle), the footer in serif italic 30 under the last mark: every figure on the site reads as one of
//        a family because none of this is a choice.

import Foundation

struct FigureCanvas {
    let spec: FigureSpec
    var scene: FigureScene
    /// Where the layout's own marks start.
    let top: Double

    var width: Double { scene.width }
    var scale: Double { spec.width.scale }
    /// The card's side margin.
    static let margin = 16.0

    init(_ spec: FigureSpec) throws {
        self.spec = spec
        scene = FigureScene(width: spec.width.pixels)
        let room = scene.width - 32
        let title = FigureStyle(.serif, 15.5, italic: true)
        guard let fitted = FigureFit.fit(spec.title, title, width: room, floor: 12.5) else {
            throw Self.tooLong("`title`", spec.title, title.sized(12.5), room: room, width: spec.width)
        }
        scene.texts.append(FigureTextMark(text: fitted.lines[0], x: scene.width / 2, y: 30, style: title.sized(fitted.size), anchor: .middle,
                                          fill: FigurePalette.ink, opacity: 0.9, owner: nil, what: "the title"))
        if let subtitle = spec.subtitle {
            let style = FigureStyle(.sans, 9.4, italic: true)
            guard let fitted = FigureFit.fit(subtitle, style, width: room, floor: 8) else {
                throw Self.tooLong("`subtitle`", subtitle, style.sized(8), room: room, width: spec.width)
            }
            scene.texts.append(FigureTextMark(text: fitted.lines[0], x: scene.width / 2, y: 47, style: style.sized(fitted.size), anchor: .middle,
                                              fill: FigurePalette.muted, opacity: nil, owner: nil, what: "the subtitle"))
            top = 62
        } else {
            top = 50
        }
    }

    /// Places the footer under `bottom`, the foot of the layout's last mark, and gives the figure its height.
    mutating func finish(bottom: Double) throws {
        guard let footer = spec.footer else {
            scene.height = (bottom + 18).rounded(.up)
            return
        }
        let room = scene.width - 32
        let style = FigureStyle(.serif, 12, italic: true)
        let given = footer.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var lines: [String] = []
        var size = style.size
        if given.count > 2 {
            throw FigureError.input("`footer` has \(given.count) lines and a figure's foot holds two: say it in one or two.")
        } else if given.count == 2 {
            for line in given {
                guard let fitted = FigureFit.fit(line, style, width: room, floor: 10.5) else {
                    throw Self.tooLong("A line of `footer`", line, style.sized(10.5), room: room, width: spec.width)
                }
                size = min(size, fitted.size)
            }
            lines = given
        } else if let only = given.first {
            guard let fitted = FigureFit.fit(only, style, width: room, floor: 10.5, lines: 2) else {
                throw Self.tooLong("`footer`", only, style.sized(10.5), room: room, width: spec.width, lines: 2)
            }
            lines = fitted.lines
            size = fitted.size
        }
        var y = bottom + 30
        for (index, line) in lines.enumerated() {
            scene.texts.append(FigureTextMark(text: line, x: scene.width / 2, y: y, style: style.sized(size), anchor: .middle, fill: FigurePalette.ink,
                                              opacity: 0.85, owner: nil, what: lines.count > 1 ? "line \(index + 1) of the footer" : "the footer"))
            y += 18
        }
        scene.height = (y - 18 + 14).rounded(.up)
    }

    /// The refusal for a run of words that fits no way: what it is, how long it is, about how long it may be, and
    /// the ways out. `drawn` is the words as they are set when that is not as they were given (a label in capitals):
    /// the length that fits is measured on those.
    static func tooLong(_ what: String, _ text: String, _ floor: FigureStyle, room: Double, width: FigureWidth, lines: Int = 1,
                        also: String? = nil, drawn: String? = nil) -> FigureError {
        let holds = FigureFit.capacity(drawn ?? text, floor, width: room, lines: lines)
        var ways = ["shorten it to about \(holds) characters"]
        if let also { ways.append(also) }
        if width != .wide { ways.append("use a wider `width`") }
        let shown = text.count > 48 ? String(text.prefix(45)) + "…" : text
        return .input("\(what) (\"\(shown)\") is \(text.count) characters and about \(holds) fit at `\(width.rawValue)`: \(listed(ways)).")
    }

    /// "a", "a or b", "a, b or c".
    static func listed(_ ways: [String]) -> String {
        guard ways.count > 1 else { return ways.joined() }
        return ways.dropLast().joined(separator: ", ") + " or " + ways[ways.count - 1]
    }
}

extension FigureTone {
    /// How a box of this tone is outlined: its colour, its weight, its dashes.
    var outline: (stroke: String, width: Double, dash: String?) {
        switch self {
        case .plain: return (FigurePalette.ink, 1.2, nil)
        case .accent: return (FigurePalette.gold, 1.5, nil)
        case .result: return (FigurePalette.green, 1.4, nil)
        case .alert: return (FigurePalette.red, 1.4, nil)
        case .quiet: return (FigurePalette.ink, 1.1, "4 3")
        }
    }
}
