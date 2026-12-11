//  WHAT: A figure placed: its size, and every mark on it with its coordinates — the boxes, the words, the lines and
//        arrowheads. What a layout makes and the drawing writes; also what `sound()` holds a placed figure to.
//  PIN:  HELD BEFORE IT IS WRITTEN. `problems()` says every way a placed figure is wrong: a word outside its box or the
//        card, two boxes or two runs of words over each other, a join through a box it does not join. A layout that
//        cannot place a description soundly refuses it; nothing unsound is written.

import Foundation

public struct FigurePoint: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

public struct FigureRect: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) { self.x = x; self.y = y; self.width = width; self.height = height }

    public var minX: Double { x }
    public var maxX: Double { x + width }
    public var minY: Double { y }
    public var maxY: Double { y + height }
    public var midX: Double { x + width / 2 }
    public var midY: Double { y + height / 2 }

    /// Grown by `amount` on every side (shrunk when negative).
    public func grown(_ amount: Double) -> FigureRect {
        FigureRect(x: x - amount, y: y - amount, width: width + amount * 2, height: height + amount * 2)
    }

    public func intersects(_ other: FigureRect) -> Bool {
        minX < other.maxX && other.minX < maxX && minY < other.maxY && other.minY < maxY
    }

    public func contains(_ other: FigureRect) -> Bool {
        other.minX >= minX && other.maxX <= maxX && other.minY >= minY && other.maxY <= maxY
    }

    public func contains(_ point: FigurePoint) -> Bool {
        point.x > minX && point.x < maxX && point.y > minY && point.y < maxY
    }
}

public enum FigureAnchor: String, Sendable {
    case start, middle, end
}

/// A box, a panel or a bar.
public struct FigureBoxMark: Equatable, Sendable {
    /// The id its words and joins name it by.
    public var id: String
    public var rect: FigureRect
    public var radius: Double
    public var fill: String
    public var stroke: String
    public var strokeWidth: Double
    public var dash: String?
}

/// One run of words on one line.
public struct FigureTextMark: Equatable, Sendable {
    public var text: String
    public var x: Double
    /// Its baseline.
    public var y: Double
    public var style: FigureStyle
    public var anchor: FigureAnchor
    public var fill: String
    public var opacity: Double?
    /// The box it stands in; nil for words that stand free.
    public var owner: String?
    /// What it is, for a sentence about it: "the title", "the note of `emitter`".
    public var what: String

    /// The room it takes, from the top of its capitals to the foot of its descenders.
    public var bounds: FigureRect {
        let width = FigureMeasure.width(text, style)
        let left: Double
        switch anchor {
        case .start: left = x
        case .middle: left = x - width / 2
        case .end: left = x - width
        }
        return FigureRect(x: left, y: y - style.size * 0.78, width: width, height: style.size)
    }
}

/// A line, a curve or an arrowhead.
public struct FigureStrokeMark: Equatable, Sendable {
    public enum Layer: Sendable { case under, over }

    /// Its path, as SVG path data; a straight line when `line` is set instead.
    public var path: String?
    public var line: (from: FigurePoint, to: FigurePoint)?
    public var fill: String?
    public var stroke: String?
    public var strokeWidth: Double
    public var dash: String?
    public var opacity: Double?
    /// Points along it, for holding it clear of boxes and words.
    public var points: [FigurePoint]
    /// The boxes it joins, which it may touch.
    public var joins: [String]
    public var layer: Layer
    public var what: String

    public static func == (a: FigureStrokeMark, b: FigureStrokeMark) -> Bool {
        a.path == b.path && a.line?.from == b.line?.from && a.line?.to == b.line?.to && a.fill == b.fill && a.stroke == b.stroke
            && a.strokeWidth == b.strokeWidth && a.dash == b.dash && a.opacity == b.opacity && a.points == b.points && a.joins == b.joins
    }
}

public struct FigureScene: Equatable, Sendable {
    public var width: Double
    public var height: Double
    public var boxes: [FigureBoxMark] = []
    public var texts: [FigureTextMark] = []
    public var strokes: [FigureStrokeMark] = []

    public init(width: Double, height: Double = 0) { self.width = width; self.height = height }

    /// The card every mark stays inside, a little in from its edge.
    var card: FigureRect { FigureRect(x: 0, y: 0, width: width, height: height).grown(-3) }

    public func box(_ id: String) -> FigureBoxMark? { boxes.first { $0.id == id } }

    /// Every way the placed figure is wrong, one sentence each; empty when it is sound.
    public func problems() -> [String] {
        var problems: [String] = []
        let card = card
        for box in boxes where !card.contains(box.rect) { problems.append("box `\(box.id)` leaves the card") }
        for (index, box) in boxes.enumerated() {
            for other in boxes[(index + 1)...] where box.rect.intersects(other.rect) && !nested(box, other) {
                problems.append("boxes `\(box.id)` and `\(other.id)` overlap")
            }
        }
        let bounds = texts.map(\.bounds)
        for (index, text) in texts.enumerated() {
            let room = bounds[index]
            if !card.contains(room) { problems.append("\(text.what) leaves the card") }
            if let owner = text.owner, let box = box(owner) {
                if !box.rect.grown(-1).contains(room) { problems.append("\(text.what) leaves its box") }
            } else {
                for box in boxes where box.rect.intersects(room) { problems.append("\(text.what) runs over box `\(box.id)`") }
            }
            for later in (index + 1)..<texts.count where room.grown(-0.5).intersects(bounds[later].grown(-0.5)) {
                problems.append("\(text.what) and \(texts[later].what) run over each other")
            }
        }
        for stroke in strokes where stroke.layer == .over {
            for point in stroke.points where !card.contains(point) {
                problems.append("\(stroke.what) leaves the card")
                break
            }
            for box in boxes where !stroke.joins.contains(box.id) {
                if stroke.points.contains(where: { box.rect.grown(-0.5).contains($0) }) { problems.append("\(stroke.what) runs through box `\(box.id)`") }
            }
            for (index, text) in texts.enumerated() where text.owner == nil {
                if stroke.points.contains(where: { bounds[index].grown(-0.5).contains($0) }) { problems.append("\(stroke.what) runs through \(text.what)") }
            }
        }
        return problems
    }

    /// Whether one box is drawn inside the other on purpose: a bar on a lane is never; nothing nests today.
    private func nested(_ a: FigureBoxMark, _ b: FigureBoxMark) -> Bool { false }
}

extension FigurePoint {
    /// Points along the straight line from `a` to `b`, both ends included.
    static func along(_ a: FigurePoint, _ b: FigurePoint) -> [FigurePoint] {
        let length = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot()
        let steps = max(2, Int(length / 3))
        return (0...steps).map { step in
            let t = Double(step) / Double(steps)
            return FigurePoint(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
        }
    }
}
