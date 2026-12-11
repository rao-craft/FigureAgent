//  WHAT: Boxes on a grid of rows, and the joins between them: what `flow` and `compare` share. Each cell's words are
//        fitted to its width, each row is as tall as its tallest cell, the rows are stacked with room for the joins
//        that cross between them, every join is routed (straight down or up, level between neighbours, or along the
//        card's side when a box is in the way), and every label finds a place that touches nothing.
//  PIN:  A JOIN NEVER CROSSES A BOX. One that would is taken along the side of the card instead, where no box is;
//        when the side is not free either, the description is refused with the row to move a box to.
//  PIN:  THE ORDER IS X, THEN Y. Where a join leaves and lands across the page depends only on the cells' columns, so
//        it is decided first; how much room the rows need between them follows from it.

import Foundation

/// One line of words in a cell.
struct GridLine {
    var text: String
    var style: FigureStyle
    var fill: String
    var what: String
}

struct GridCell {
    let id: String
    let box: FigureBox
    var row: Int
    /// Its place in its row, from the left.
    var column: Int
    var x = 0.0
    var width = 0.0
    var y = 0.0
    var height = 0.0
    var lines: [GridLine] = []

    var rect: FigureRect { FigureRect(x: x, y: y, width: width, height: height) }
}

struct GridJoin {
    let from: Int
    let to: Int
    let kind: FigureArrowKind
    let label: String?
}

struct FigureGrid {
    var canvas: FigureCanvas
    var cells: [GridCell]
    var joins: [GridJoin]
    /// Where the first row starts.
    var top: Double
    /// The room between two rows no join crosses.
    var quietGap: Double
    /// The joins taken along the card's side, by index.
    var side: Set<Int>
    /// Whether a cell that is too narrow for its words could be given a row of its own.
    var rowsAreChosen: Bool

    var scale: Double { canvas.scale }
    var width: Double { canvas.width }

    static let head = 7.0
    static let headHalf = 4.0

    // MARK: - Reading the description

    /// The boxes' ids, as given or `b1`, `b2`, …; refused when two are alike.
    static func ids(_ boxes: [FigureBox]) throws -> [String] {
        var ids: [String] = []
        for (index, box) in boxes.enumerated() {
            let given = box.id?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let id = given.isEmpty ? "b\(index + 1)" : given
            if ids.contains(id) { throw FigureError.input("Two boxes have the id `\(id)`: give each box an id of its own.") }
            ids.append(id)
        }
        return ids
    }

    /// The description's arrows as joins between cells, each end found by its box's id (or its label, said the same).
    static func joins(_ arrows: [FigureArrow], ids: [String], boxes: [FigureBox], layout: FigureLayout) throws -> [GridJoin] {
        func find(_ name: String) -> Int? {
            let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if let index = ids.firstIndex(of: wanted) { return index }
            if let index = ids.firstIndex(where: { $0.lowercased() == wanted.lowercased() }) { return index }
            return boxes.firstIndex { $0.label?.trimmingCharacters(in: .whitespaces).lowercased() == wanted.lowercased() }
        }
        var joins: [GridJoin] = []
        for arrow in arrows {
            guard let from = arrow.from, let to = arrow.to else {
                throw FigureError.input("An arrow in `\(layout.rawValue)` runs `from` one box `to` another: give both ids (the boxes are \(listed(ids))).")
            }
            guard let a = find(from) else { throw FigureError.input("An arrow names `\(from)`, and no box has that id: the boxes are \(listed(ids)).") }
            guard let b = find(to) else { throw FigureError.input("An arrow names `\(to)`, and no box has that id: the boxes are \(listed(ids)).") }
            guard a != b else { throw FigureError.input("An arrow runs from `\(ids[a])` to itself: join two boxes, or leave it out.") }
            let label = arrow.label?.trimmingCharacters(in: .whitespacesAndNewlines)
            let join = GridJoin(from: a, to: b, kind: arrow.kind ?? .arrow, label: (label ?? "").isEmpty ? nil : label)
            if !joins.contains(where: { $0.from == a && $0.to == b }) { joins.append(join) }
        }
        return joins
    }

    static func listed(_ ids: [String]) -> String { ids.map { "`\($0)`" }.joined(separator: ", ") }

    // MARK: - Styles

    static func labelStyle(_ scale: Double) -> FigureStyle { FigureStyle(.sans, 9 * scale, bold: true, spacing: 0.03) }
    static func noteStyle(_ scale: Double) -> FigureStyle { FigureStyle(.sans, 7 * scale) }
    static func codeStyle(_ scale: Double, alone: Bool) -> FigureStyle { FigureStyle(.mono, (alone ? 9 : 7.2) * scale) }
    static func joinStyle(_ scale: Double) -> FigureStyle { FigureStyle(.sans, 8.4 * scale, bold: true) }
    static func pad(_ scale: Double) -> Double { 7 * scale }

    /// The widest a cell's words are at their full size: what a box with a row to itself is made wide enough for.
    static func natural(_ box: FigureBox, scale: Double) -> Double {
        var widest = 0.0
        if let label = said(box.label) { widest = max(widest, FigureMeasure.width(label.uppercased(), labelStyle(scale))) }
        if let code = said(box.code) { widest = max(widest, FigureMeasure.width(code, codeStyle(scale, alone: said(box.label) == nil))) }
        if let note = said(box.note) { widest = max(widest, FigureMeasure.width(note, noteStyle(scale))) }
        return widest
    }

    static func said(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    // MARK: - Words

    /// Fits each cell's words to its width, and makes each row as tall as its tallest cell.
    mutating func fill() throws {
        let scale = scale
        for index in cells.indices {
            let cell = cells[index]
            let room = cell.width - Self.pad(scale) * 2
            let sharesRow = cells.contains { $0.row == cell.row && $0.id != cell.id }
            let also = sharesRow && rowsAreChosen ? "give the box a row of its own" : nil
            var lines: [GridLine] = []
            let label = Self.said(cell.box.label)
            if let label {
                let style = Self.labelStyle(scale)
                guard let fitted = FigureFit.fit(label.uppercased(), style, width: room, floor: 7.4 * scale, lines: 2) else {
                    throw FigureCanvas.tooLong("The label of box `\(cell.id)`", label, style.sized(7.4 * scale), room: room, width: canvas.spec.width, lines: 2, also: also,
                                               drawn: label.uppercased())
                }
                lines += fitted.lines.map { GridLine(text: $0, style: style.sized(fitted.size), fill: FigurePalette.ink, what: "the label of `\(cell.id)`") }
            }
            if let code = Self.said(cell.box.code) {
                let alone = label == nil
                let style = Self.codeStyle(scale, alone: alone)
                let floor = (alone ? 7 : 6) * scale
                guard let fitted = FigureFit.fit(code, style, width: room, floor: floor) else {
                    throw FigureCanvas.tooLong("The code of box `\(cell.id)`", code, style.sized(floor), room: room, width: canvas.spec.width, also: also)
                }
                lines.append(GridLine(text: fitted.lines[0], style: style.sized(fitted.size), fill: alone ? FigurePalette.ink : FigurePalette.muted,
                                      what: "the code of `\(cell.id)`"))
            }
            if let note = Self.said(cell.box.note) {
                let style = Self.noteStyle(scale)
                guard let fitted = FigureFit.fit(note, style, width: room, floor: 6.2 * scale, lines: 2) else {
                    throw FigureCanvas.tooLong("The note of box `\(cell.id)`", note, style.sized(6.2 * scale), room: room, width: canvas.spec.width, lines: 2, also: also)
                }
                lines += fitted.lines.map { GridLine(text: $0, style: style.sized(fitted.size), fill: FigurePalette.muted, what: "the note of `\(cell.id)`") }
            }
            guard !lines.isEmpty else { throw FigureError.input("Box `\(cell.id)` has no words: give it a `label`.") }
            cells[index].lines = lines
        }
        let heights = [30.0, 40, 52, 63, 74, 85]
        let rows = Set(cells.map(\.row))
        for row in rows {
            let tallest = cells.filter { $0.row == row }.map { heights[min($0.lines.count, heights.count) - 1] * scale }.max() ?? 30
            for index in cells.indices where cells[index].row == row { cells[index].height = tallest.rounded() }
        }
    }

    // MARK: - Joins

    /// How a join that runs between two rows leaves and lands across the page.
    private struct Plan {
        var startX: Double
        var endX: Double
        var slanted: Bool { abs(startX - endX) > 0.5 }
    }

    private func isSide(_ index: Int) -> Bool { side.contains(index) }

    private func crosses(_ join: GridJoin) -> Bool { cells[join.from].row != cells[join.to].row }

    private func plan(_ join: GridJoin) -> Plan {
        let a = cells[join.from], b = cells[join.to]
        let clear = 12.0
        var plan: Plan
        if b.x + b.width / 2 >= a.x + clear, b.x + b.width / 2 <= a.x + a.width - clear {
            plan = Plan(startX: b.x + b.width / 2, endX: b.x + b.width / 2)
        } else if a.x + a.width / 2 >= b.x + clear, a.x + a.width / 2 <= b.x + b.width - clear {
            plan = Plan(startX: a.x + a.width / 2, endX: a.x + a.width / 2)
        } else {
            let low = max(a.x, b.x) + clear, high = min(a.x + a.width, b.x + b.width) - clear
            if low <= high {
                plan = Plan(startX: (low + high) / 2, endX: (low + high) / 2)
            } else {
                let sourceMid = a.x + a.width / 2, targetMid = b.x + b.width / 2
                let start = sourceMid + min(max(targetMid - sourceMid, -a.width * 0.2), a.width * 0.2)
                let end = targetMid + min(max(start - targetMid, -b.width * 0.2), b.width * 0.2)
                plan = Plan(startX: start, endX: end)
            }
        }
        // A pair that runs both ways stands apart: down on the left, up on the right.
        if !plan.slanted, joins.contains(where: { $0.from == join.to && $0.to == join.from && $0.kind != .same }) {
            let shift = a.row < b.row ? -5.0 : 5.0
            plan.startX += shift
            plan.endX += shift
        }
        return plan
    }

    /// The gap a straight join's label sits in: the one next to its source, on the way to its target.
    private func labelGap(_ join: GridJoin) -> Int {
        let a = cells[join.from].row, b = cells[join.to].row
        return a < b ? a : a - 1
    }

    /// Stacks the rows from `top`, with room between them for what crosses, and gives the foot of the last.
    mutating func stack() -> Double {
        let rows = (cells.map(\.row).max() ?? 0) + 1
        var gaps = Array(repeating: quietGap, count: max(rows - 1, 0))
        let labelledSide = joins.indices.contains { isSide($0) && joins[$0].label != nil }
        for gap in gaps.indices {
            var room = labelledSide ? max(quietGap, 20) : quietGap
            for (index, join) in joins.enumerated() where crosses(join) && !isSide(index) && join.kind != .same {
                let low = min(cells[join.from].row, cells[join.to].row), high = max(cells[join.from].row, cells[join.to].row)
                guard low <= gap, gap < high else { continue }
                room = max(room, 20)
                if join.label != nil, labelGap(join) == gap { room = max(room, 28) }
                if plan(join).slanted { room = max(room, 34) }
            }
            gaps[gap] = room
        }
        var y = top
        var bottom = top
        for row in 0..<rows {
            let height = cells.first { $0.row == row }?.height ?? 0
            for index in cells.indices where cells[index].row == row { cells[index].y = y }
            bottom = y + height
            y = bottom + (row < gaps.count ? gaps[row] : 0)
        }
        return bottom
    }

    /// The middle of the gap under row `gap`.
    private func middle(ofGap gap: Int) -> Double {
        let above = cells.filter { $0.row == gap }.map { $0.y + $0.height }.max() ?? top
        let below = cells.filter { $0.row == gap + 1 }.map(\.y).min() ?? above
        return (above + below) / 2
    }

    /// Whether a cell is the last (or first) in its row: the side of the card beside it is free.
    private func isOutermost(_ cell: GridCell, right: Bool) -> Bool {
        !cells.contains { $0.row == cell.row && (right ? $0.x > cell.x : $0.x < cell.x) }
    }

    /// Which side of the card a join is taken along; nil when neither is free.
    private func sideChoice(_ join: GridJoin) -> Bool? {
        let a = cells[join.from], b = cells[join.to]
        if isOutermost(a, right: true), isOutermost(b, right: true) { return true }
        if isOutermost(a, right: false), isOutermost(b, right: false) { return false }
        return nil
    }

    /// How far in from the usual margin the cells must stand so the joins along the side have room.
    static func sideRoom(_ count: Int) -> Double { count == 0 ? 0 : 14 + 6 * Double(count - 1) }

    /// How many joins go along the busier side of the card, once the cells have their places across the page.
    func sideCount() -> Int {
        var right = 0, left = 0
        for index in side.sorted() where joins.indices.contains(index) {
            switch sideChoice(joins[index]) {
            case true?: right += 1
            case false?: left += 1
            case nil: break
            }
        }
        return max(right, left)
    }

    // MARK: - Drawing

    struct Drawn {
        var scene: FigureScene
        /// The straight joins a box stands in the way of: to be taken along the side instead.
        var blocked: Set<Int>
    }

    /// The cells and joins as marks on the canvas, and the figure finished; or the joins found blocked, for another go.
    mutating func draw() throws -> Drawn {
        try fill()
        let bottom = stack()
        let scale = scale

        // Straight joins a box is in the way of go along the side on the next go.
        var blocked: Set<Int> = []
        for (index, join) in joins.enumerated() where crosses(join) && !isSide(index) && join.kind != .same {
            let (from, to) = ends(join, plan(join))
            let others = cells.enumerated().filter { $0.offset != join.from && $0.offset != join.to }.map { $0.element.rect.grown(3) }
            if FigurePoint.along(from, to).contains(where: { point in others.contains { $0.contains(point) } }) { blocked.insert(index) }
        }
        if !blocked.isEmpty { return Drawn(scene: canvas.scene, blocked: blocked) }

        var scene = canvas.scene
        for cell in cells {
            let outline = (cell.box.tone ?? .plain).outline
            scene.boxes.append(FigureBoxMark(id: cell.id, rect: cell.rect, radius: 9, fill: FigurePalette.box, stroke: outline.stroke,
                                             strokeWidth: outline.width, dash: outline.dash))
            let pitch = 11.5 * scale
            var y = cell.y + cell.height / 2 - Double(cell.lines.count - 1) * pitch / 2 + 4.2 * scale
            if cell.lines.count == 1 { y = cell.y + cell.height / 2 + cell.lines[0].style.size * 0.34 }
            for line in cell.lines {
                scene.texts.append(FigureTextMark(text: line.text, x: cell.x + cell.width / 2, y: y, style: line.style, anchor: .middle, fill: line.fill,
                                                  opacity: nil, owner: cell.id, what: line.what))
                y += pitch
            }
        }

        struct Label { var text: String; var places: [(x: Double, y: Double, anchor: FigureAnchor)]; var between: String }
        var labels: [Label] = []
        var segments: [(join: Int, from: FigurePoint, to: FigurePoint)] = []
        var rightLane = 0, leftLane = 0
        let style = Self.joinStyle(scale)
        for (index, join) in joins.enumerated() {
            let a = cells[join.from], b = cells[join.to]
            let between = "from `\(a.id)` to `\(b.id)`"
            if join.kind == .same {
                guard a.row == b.row, abs(a.column - b.column) == 1 else {
                    throw FigureError.input("`same` marks two boxes side by side, and `\(a.id)` and `\(b.id)` are not neighbours in one row: put them side by side, or use an arrow.")
                }
                let x = (min(a.x + a.width, b.x + b.width) + max(a.x, b.x)) / 2
                scene.texts.append(FigureTextMark(text: "≈", x: x, y: a.y + a.height / 2 + 4, style: FigureStyle(.sans, 12 * scale), anchor: .middle,
                                                  fill: FigurePalette.muted, opacity: nil, owner: nil, what: "the ≈ between `\(a.id)` and `\(b.id)`"))
                continue
            }
            let colour = join.kind == .dashed ? FigurePalette.gold : FigurePalette.ink
            let dash = join.kind == .dashed ? "3 3" : nil
            let weight = join.kind == .arrow ? 1.2 : 1.1
            let opacity: Double? = join.kind == .line ? 0.7 : nil
            let headed = join.kind != .line
            let what = "the arrow \(between)"

            if isSide(index) {
                guard let right = sideChoice(join) else {
                    throw FigureError.input("The arrow \(between) has a box in its way, and can only go round along the card's side from the last box of a row to the last box of another (or the first to the first): move `\(a.id)` or `\(b.id)` to the end of its row, put them in rows next to each other, or leave the arrow out.")
                }
                let lane = right ? rightLane : leftLane
                if right { rightLane += 1 } else { leftLane += 1 }
                let gutter = right ? width - FigureCanvas.margin - 4 - 6 * Double(lane) : FigureCanvas.margin + 4 + 6 * Double(lane)
                let sign = right ? 1.0 : -1.0
                let startX = right ? a.x + a.width : a.x, endX = right ? b.x + b.width : b.x
                let startY = a.y + a.height / 2, endY = b.y + b.height / 2
                let turn = 6.0, up = endY < startY ? -1.0 : 1.0
                let stop = endX + sign * (headed ? Self.head : 0)
                let n = FigureSVG.number
                let path = "M\(n(startX)) \(n(startY)) H\(n(gutter - sign * turn)) Q\(n(gutter)) \(n(startY)) \(n(gutter)) \(n(startY + up * turn)) "
                    + "V\(n(endY - up * turn)) Q\(n(gutter)) \(n(endY)) \(n(gutter - sign * turn)) \(n(endY)) H\(n(stop))"
                let points = FigurePoint.along(FigurePoint(startX, startY), FigurePoint(gutter, startY))
                    + FigurePoint.along(FigurePoint(gutter, startY), FigurePoint(gutter, endY))
                    + FigurePoint.along(FigurePoint(gutter, endY), FigurePoint(stop, endY))
                scene.strokes.append(FigureStrokeMark(path: path, line: nil, fill: nil, stroke: colour, strokeWidth: weight, dash: dash, opacity: opacity,
                                                      points: points, joins: [a.id, b.id], layer: .over, what: what))
                if headed {
                    scene.strokes.append(Self.headMark(tip: FigurePoint(endX, endY), from: FigurePoint(endX + sign * 20, endY), colour: colour, joins: [a.id, b.id], what: what))
                }
                if let label = join.label {
                    let low = min(a.row, b.row), high = max(a.row, b.row)
                    let centre = (startY + endY) / 2
                    let gaps = (low..<high).map { middle(ofGap: $0) }.sorted { abs($0 - centre) < abs($1 - centre) }
                    labels.append(Label(text: label, places: gaps.map { (gutter - sign * 6, $0 + style.size * 0.34, right ? .end : .start) }, between: between))
                }
                continue
            }

            if a.row == b.row {
                guard abs(a.column - b.column) == 1 else {
                    throw FigureError.input("Boxes `\(a.id)` and `\(b.id)` share a row with another box between them, and an arrow there joins neighbours: move one of them to another row, or leave the arrow out.")
                }
                let leftToRight = a.x < b.x
                // A pair that runs both ways stands apart: rightwards above, leftwards below.
                let paired = joins.contains { $0.from == join.to && $0.to == join.from && $0.kind != .same }
                let y = a.y + a.height / 2 + (paired ? (leftToRight ? -5 : 5) : 0)
                let from = FigurePoint(leftToRight ? a.x + a.width : a.x, y), to = FigurePoint(leftToRight ? b.x : b.x + b.width, y)
                scene.strokes += Self.arrowMarks(from: from, to: to, headed: headed, colour: colour, weight: weight, dash: dash, opacity: opacity,
                                                 joins: [a.id, b.id], what: what)
                segments.append((index, from, to))
                if let label = join.label {
                    // Over the line, clear of its head.
                    let x = (from.x + to.x) / 2 - (headed ? (leftToRight ? Self.head : -Self.head) / 2 : 0)
                    let above = (x, y - 5, FigureAnchor.middle), below = (x, y + 5 + style.size * 0.78, FigureAnchor.middle)
                    labels.append(Label(text: label, places: paired && !leftToRight ? [below, above] : [above, below], between: between))
                }
                continue
            }

            let plan = plan(join)
            let (from, to) = ends(join, plan)
            scene.strokes += Self.arrowMarks(from: from, to: to, headed: headed, colour: colour, weight: weight, dash: dash, opacity: opacity,
                                             joins: [a.id, b.id], what: what)
            segments.append((index, from, to))
            if let label = join.label {
                let y = middle(ofGap: labelGap(join))
                let t = abs(to.y - from.y) < 0.01 ? 0.5 : (y - from.y) / (to.y - from.y)
                let x = from.x + (to.x - from.x) * t
                let baseline = y + style.size * 0.34
                labels.append(Label(text: label, places: [(x + 8, baseline, .start), (x - 8, baseline, .end), (x, y - 7, .middle)], between: between))
            }
        }

        // Two joins that cross are two things said at once: refused, with the boxes to put in the other order.
        for (first, one) in segments.enumerated() {
            for other in segments[(first + 1)...] {
                let j = joins[one.join], k = joins[other.join]
                guard Set([j.from, j.to]).isDisjoint(with: [k.from, k.to]), Self.cross(one.from, one.to, other.from, other.to) else { continue }
                let a = cells[j.from], b = cells[j.to], c = cells[k.from], d = cells[k.to]
                var way = "put the boxes of a row in the other order so they do not"
                if rowsAreChosen, a.row == c.row, b.row == d.row { way = "put `\(d.id)` before `\(b.id)` in its row, or `\(c.id)` before `\(a.id)`" }
                throw FigureError.input("The arrows from `\(a.id)` to `\(b.id)` and from `\(c.id)` to `\(d.id)` cross: \(way), or leave one of them out.")
            }
        }

        // Each label takes the first of its places that touches nothing; smaller before it is refused.
        for label in labels {
            var placed = false
            search: for size in [style.size, 7.2 * scale] {
                for place in label.places {
                    let mark = FigureTextMark(text: label.text, x: place.x, y: place.y, style: style.sized(size), anchor: place.anchor,
                                              fill: FigurePalette.gold, opacity: nil, owner: nil, what: "the label \"\(label.text)\"")
                    let room = mark.bounds.grown(1.5)
                    let card = FigureRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude).grown(-4)
                    guard room.minX >= card.minX, room.maxX <= card.maxX else { continue }
                    if scene.boxes.contains(where: { $0.rect.intersects(room) }) { continue }
                    if scene.texts.contains(where: { $0.bounds.intersects(room) }) { continue }
                    if scene.strokes.contains(where: { stroke in stroke.points.contains { room.contains($0) } }) { continue }
                    scene.texts.append(mark)
                    placed = true
                    break search
                }
            }
            guard placed else {
                throw FigureError.input("The label \"\(label.text)\" on the arrow \(label.between) has no room beside it: shorten it, or leave it out and say it in a box's `note`.")
            }
        }

        canvas.scene = scene
        try canvas.finish(bottom: bottom)
        return Drawn(scene: canvas.scene, blocked: [])
    }

    /// Where a join between two rows leaves its source and lands on its target.
    private func ends(_ join: GridJoin, _ plan: Plan) -> (FigurePoint, FigurePoint) {
        let a = cells[join.from], b = cells[join.to]
        if a.row < b.row { return (FigurePoint(plan.startX, a.y + a.height), FigurePoint(plan.endX, b.y)) }
        return (FigurePoint(plan.startX, a.y), FigurePoint(plan.endX, b.y + b.height))
    }

    /// Whether the straight lines `a`–`b` and `c`–`d` cross each other between their ends.
    static func cross(_ a: FigurePoint, _ b: FigurePoint, _ c: FigurePoint, _ d: FigurePoint) -> Bool {
        func side(_ p: FigurePoint, _ q: FigurePoint, _ r: FigurePoint) -> Double { (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) }
        let one = side(a, b, c), two = side(a, b, d), three = side(c, d, a), four = side(c, d, b)
        return one * two < 0 && three * four < 0
    }

    /// A straight join: its line, stopped short of its head, and the head.
    static func arrowMarks(from: FigurePoint, to: FigurePoint, headed: Bool, colour: String, weight: Double, dash: String?, opacity: Double?,
                           joins: [String], what: String) -> [FigureStrokeMark] {
        let length = ((to.x - from.x) * (to.x - from.x) + (to.y - from.y) * (to.y - from.y)).squareRoot()
        guard length > 0.01 else { return [] }
        let ux = (to.x - from.x) / length, uy = (to.y - from.y) / length
        let stop = headed ? FigurePoint(to.x - ux * head, to.y - uy * head) : to
        var marks = [FigureStrokeMark(path: nil, line: (from, stop), fill: nil, stroke: colour, strokeWidth: weight, dash: dash, opacity: opacity,
                                      points: FigurePoint.along(from, stop), joins: joins, layer: .over, what: what)]
        if headed { marks.append(headMark(tip: to, from: from, colour: colour, joins: joins, what: what)) }
        return marks
    }

    /// An arrowhead at `tip`, pointing away from `from`.
    static func headMark(tip: FigurePoint, from: FigurePoint, colour: String, joins: [String], what: String) -> FigureStrokeMark {
        let length = max(((tip.x - from.x) * (tip.x - from.x) + (tip.y - from.y) * (tip.y - from.y)).squareRoot(), 0.01)
        let ux = (tip.x - from.x) / length, uy = (tip.y - from.y) / length
        let base = FigurePoint(tip.x - ux * head, tip.y - uy * head)
        let one = FigurePoint(base.x - uy * headHalf, base.y + ux * headHalf), two = FigurePoint(base.x + uy * headHalf, base.y - ux * headHalf)
        let n = FigureSVG.number
        return FigureStrokeMark(path: "M\(n(tip.x)) \(n(tip.y)) L\(n(one.x)) \(n(one.y)) L\(n(two.x)) \(n(two.y)) Z", line: nil, fill: colour, stroke: nil,
                                strokeWidth: 0, dash: nil, opacity: nil, points: [tip, base, one, two], joins: joins, layer: .over, what: what)
    }
}
