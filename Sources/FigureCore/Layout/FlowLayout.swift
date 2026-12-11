//  WHAT: `flow` and `compare`, the two layouts of boxes and arrows. `flow` reads each box's `row`: boxes that share a row
//        sit side by side, a box with none takes the row after the one before it, and with no `arrows` a single column
//        points each box at the next. `compare` reads each box's `group`: one column per group under its heading, the
//        boxes of each level with the others', and only the arrows it is given.
//  PIN:  THE GRID DOES THE REST. Both only say which row and column a box is in and how wide a column is; the fitting,
//        stacking, routing and labelling are `FigureGrid`'s, so the two cannot drift apart.

import Foundation

enum FlowLayout {
    /// How many boxes a row holds side by side.
    static func across(_ width: FigureWidth) -> Int {
        switch width {
        case .float: return 3
        case .medium: return 4
        case .wide: return 5
        }
    }

    static func scene(_ spec: FigureSpec) throws -> FigureScene {
        let canvas = try FigureCanvas(spec)
        let scale = canvas.scale
        let ids = try FigureGrid.ids(spec.boxes)

        // Rows: as given; a box with none takes the row after the box before it.
        var given: [Int] = []
        var previous = 0
        for (index, box) in spec.boxes.enumerated() {
            if let row = box.row {
                guard row >= 1 else { throw FigureError.input("Box `\(ids[index])` is in row \(row): rows count from 1.") }
                previous = row
            } else {
                previous += 1
            }
            given.append(previous)
        }
        let order = Array(Set(given)).sorted()
        let rows = given.map { order.firstIndex(of: $0) ?? 0 }
        let limit = across(spec.width)
        for row in order.indices {
            let count = rows.filter { $0 == row }.count
            guard count <= limit else {
                throw FigureError.input("Row \(order[row]) holds \(count) boxes and `\(spec.width.rawValue)` holds \(limit) side by side: move some to another row\(spec.width == .wide ? "" : ", or use a wider `width`").")
            }
        }

        // Joins: as given; with none, a single column points each box at the next.
        let single = order.count == spec.boxes.count
        let joins: [GridJoin]
        if let arrows = spec.arrows {
            joins = try FigureGrid.joins(arrows, ids: ids, boxes: spec.boxes, layout: .flow)
        } else if single {
            let inOrder = spec.boxes.indices.sorted { rows[$0] < rows[$1] }
            joins = zip(inOrder, inOrder.dropFirst()).map { GridJoin(from: $0, to: $1, kind: .arrow, label: nil) }
        } else {
            joins = []
        }

        func placed(extra: Double) throws -> [GridCell] {
            let left = FigureCanvas.margin + extra
            let room = canvas.width - left * 2
            let pad = FigureGrid.pad(scale)
            let alone = spec.boxes.indices.filter { index in rows.filter { $0 == rows[index] }.count == 1 }
            let widest = alone.map { FigureGrid.natural(spec.boxes[$0], scale: scale) }.max() ?? 0
            let singleWidth = min(room, max(widest + pad * 2 + 16, max(170, room * 0.4)))
            var cells: [GridCell] = []
            for row in order.indices {
                let members = spec.boxes.indices.filter { rows[$0] == row }
                if members.count == 1 {
                    var cell = GridCell(id: ids[members[0]], box: spec.boxes[members[0]], row: row, column: 0)
                    cell.width = singleWidth.rounded()
                    cell.x = ((canvas.width - cell.width) / 2).rounded()
                    cells.append(cell)
                    continue
                }
                let gaps = try zip(members, members.dropFirst()).map { try between($0, $1, joins: joins, ids: ids, room: room, scale: scale, width: spec.width) }
                let width = ((room - gaps.reduce(0, +)) / Double(members.count)).rounded(.down)
                // Centred on the card, so the middle box of three stands under a box with a row to itself.
                var x = (canvas.width - width * Double(members.count) - gaps.reduce(0, +)) / 2
                for (column, member) in members.enumerated() {
                    var cell = GridCell(id: ids[member], box: spec.boxes[member], row: row, column: column)
                    cell.width = width
                    cell.x = x
                    cells.append(cell)
                    x += width + (column < gaps.count ? gaps[column] : 0)
                }
            }
            // The grid reads cells by their box's index.
            return spec.boxes.indices.map { index in cells.first { $0.id == ids[index] }! }
        }

        return try routed(canvas: canvas, joins: joins, top: canvas.top, quietGap: 14, rowsAreChosen: true, placed: placed)
    }

    /// The room between two neighbours in a row: enough for an arrow's head, for `≈`, or for the label of a join
    /// between them.
    static func between(_ one: Int, _ other: Int, joins: [GridJoin], ids: [String], room: Double, scale: Double, width: FigureWidth) throws -> Double {
        var gap = 16.0
        for join in joins where (join.from == one && join.to == other) || (join.from == other && join.to == one) {
            if join.kind == .same { gap = max(gap, 22) }
            guard let label = join.label, join.kind != .same else { continue }
            let style = FigureGrid.joinStyle(scale)
            let most = room * 0.34
            // The label, the arrow's head beside it, and air at both ends.
            var needed = FigureMeasure.width(label, style) + 22
            if needed > most { needed = FigureMeasure.width(label, style.sized(7.2 * scale)) + 22 }
            guard needed <= most else {
                throw FigureCanvas.tooLong("The label on the arrow from `\(ids[join.from])` to `\(ids[join.to])`", label, style.sized(7.2 * scale), room: most - 22,
                                           width: width, also: "leave it out")
            }
            gap = max(gap, needed.rounded(.up))
        }
        return gap
    }

    /// Places, fits and routes a grid, taking along the card's side each join a box is found in the way of, until
    /// nothing is; `placed` gives the cells their places across the page, `extra` in from the usual margin.
    static func routed(canvas: FigureCanvas, joins: [GridJoin], top: Double, quietGap: Double, rowsAreChosen: Bool,
                       placed: (Double) throws -> [GridCell]) throws -> FigureScene {
        var side: Set<Int> = []
        for _ in 0..<6 {
            var grid = FigureGrid(canvas: canvas, cells: try placed(0), joins: joins, top: top, quietGap: quietGap, side: side, rowsAreChosen: rowsAreChosen)
            let count = grid.sideCount()
            if count > 0 { grid.cells = try placed(FigureGrid.sideRoom(count)) }
            let drawn = try grid.draw()
            if drawn.blocked.isEmpty { return drawn.scene }
            side.formUnion(drawn.blocked)
        }
        throw FigureError.input("The arrows cannot all be drawn without crossing a box: join boxes in rows next to each other, or leave an arrow out.")
    }
}

enum CompareLayout {
    static func scene(_ spec: FigureSpec) throws -> FigureScene {
        let canvas = try FigureCanvas(spec)
        let scale = canvas.scale
        let ids = try FigureGrid.ids(spec.boxes)
        var groups: [String] = []
        var columnOf: [Int] = []
        for (index, box) in spec.boxes.enumerated() {
            guard let group = FigureGrid.said(box.group) else {
                throw FigureError.input("In `compare` every box names its column in `group`, and box `\(ids[index])` has none: give it the heading of the column it belongs to.")
            }
            if let column = groups.firstIndex(of: group) {
                columnOf.append(column)
            } else {
                groups.append(group)
                columnOf.append(groups.count - 1)
            }
        }
        let limit = FlowLayout.across(spec.width)
        guard groups.count >= 2 else {
            throw FigureError.input("`compare` sets columns side by side and every box is in the group \"\(groups.first ?? "")\": give the boxes two or more `group`s, or use `flow`.")
        }
        guard groups.count <= limit else {
            throw FigureError.input("There are \(groups.count) groups and `\(spec.width.rawValue)` holds \(limit) columns\(spec.width == .wide ? ": use fewer groups" : ": use fewer groups or a wider `width`").")
        }
        var rowOf: [Int] = []
        var counts = Array(repeating: 0, count: groups.count)
        for column in columnOf {
            rowOf.append(counts[column])
            counts[column] += 1
        }
        let joins = try FigureGrid.joins(spec.arrows ?? [], ids: ids, boxes: spec.boxes, layout: .compare)

        // Where each column stands: all as wide as each other, the room between two the most any of their rows needs.
        func columns(extra: Double) throws -> (starts: [Double], width: Double) {
            let room = canvas.width - (FigureCanvas.margin + extra) * 2
            var gaps = Array(repeating: 20.0, count: groups.count - 1)
            for row in 0..<(counts.max() ?? 0) {
                for column in gaps.indices {
                    guard let one = spec.boxes.indices.first(where: { rowOf[$0] == row && columnOf[$0] == column }),
                          let other = spec.boxes.indices.first(where: { rowOf[$0] == row && columnOf[$0] == column + 1 }) else { continue }
                    gaps[column] = max(gaps[column], try FlowLayout.between(one, other, joins: joins, ids: ids, room: room, scale: scale, width: spec.width))
                }
            }
            let width = ((room - gaps.reduce(0, +)) / Double(groups.count)).rounded(.down)
            var starts: [Double] = []
            var x = (canvas.width - width * Double(groups.count) - gaps.reduce(0, +)) / 2
            for column in groups.indices {
                starts.append(x)
                x += width + (column < gaps.count ? gaps[column] : 0)
            }
            return (starts, width)
        }

        func placed(extra: Double) throws -> [GridCell] {
            let (starts, width) = try columns(extra: extra)
            return spec.boxes.indices.map { index in
                var cell = GridCell(id: ids[index], box: spec.boxes[index], row: rowOf[index], column: columnOf[index])
                cell.width = width
                cell.x = starts[columnOf[index]]
                return cell
            }
        }

        // The headings stand over where the columns end up: a first go finds how far in the side joins push them.
        let headingStyle = FigureStyle(.sans, 9 * scale, bold: true, spacing: 0.1)
        func headed(_ canvas: FigureCanvas, extra: Double) throws -> FigureCanvas {
            var canvas = canvas
            let (starts, width) = try columns(extra: extra)
            for (column, group) in groups.enumerated() {
                guard let fitted = FigureFit.fit(group.uppercased(), headingStyle, width: width, floor: 7.6 * scale) else {
                    throw FigureCanvas.tooLong("The group \"\(group)\"", group, headingStyle.sized(7.6 * scale), room: width, width: spec.width, drawn: group.uppercased())
                }
                canvas.scene.texts.append(FigureTextMark(text: fitted.lines[0], x: starts[column] + width / 2, y: canvas.top + 16,
                                                         style: headingStyle.sized(fitted.size), anchor: .middle, fill: FigurePalette.gold, opacity: nil,
                                                         owner: nil, what: "the heading \"\(group)\""))
            }
            return canvas
        }

        var side: Set<Int> = []
        for _ in 0..<6 {
            var grid = FigureGrid(canvas: canvas, cells: try placed(extra: 0), joins: joins, top: canvas.top + 28, quietGap: 10, side: side, rowsAreChosen: false)
            let extra = FigureGrid.sideRoom(grid.sideCount())
            grid.cells = try placed(extra: extra)
            grid.canvas = try headed(canvas, extra: extra)
            let drawn = try grid.draw()
            if drawn.blocked.isEmpty { return drawn.scene }
            side.formUnion(drawn.blocked)
        }
        throw FigureError.input("The arrows cannot all be drawn without crossing a box: join boxes next to each other, or leave an arrow out.")
    }
}
