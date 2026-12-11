//  WHAT: `lanes`: a timeline. Each box is a lane with its name and a line about it on the left and its `bars` on the
//        right, each bar from `start` to `end` (0 to 100 across the timeline); bars that overlap in time stand one under
//        the other. An arrow with `at` is a moment, a dashed line down every lane with its label at the head.
//  PIN:  TIME IS A HUNDRED PARTS. A description says when a run starts and ends, never where: 0 is the left end of the
//        timeline and 100 the right, at any width.

import Foundation

enum LanesLayout {
    static let most = 8

    static func scene(_ spec: FigureSpec) throws -> FigureScene {
        var canvas = try FigureCanvas(spec)
        let ids = try FigureGrid.ids(spec.boxes)
        let scale: Double
        switch spec.width {
        case .wide: scale = 1
        case .medium: scale = 0.92
        case .float: scale = 0.84
        }
        guard spec.boxes.count <= most else {
            throw FigureError.input("There are \(spec.boxes.count) lanes and a figure holds \(most): show fewer.")
        }
        let left = spec.width == .wide ? 24.0 : 16.0
        let nameStyle = FigureStyle(.mono, 10.5 * scale, bold: true)
        let noteStyle = FigureStyle(.sans, 8 * scale)
        let barStyle = FigureStyle(.sans, 7.6 * (spec.width == .float ? 0.92 : 1))
        let markStyle = FigureStyle(.sans, 8.4 * scale, bold: true)

        // The column of names: as wide as the widest, up to a little over a third of the card.
        var widest = 0.0
        for (index, box) in spec.boxes.enumerated() {
            guard let label = FigureGrid.said(box.label) else {
                throw FigureError.input("In `lanes` each box is a lane and its `label` names it, and box `\(ids[index])` has none: give it one.")
            }
            widest = max(widest, FigureMeasure.width(label, nameStyle))
            if let note = FigureGrid.said(box.note) { widest = max(widest, min(FigureMeasure.width(note, noteStyle), canvas.width * 0.3)) }
        }
        let column = min(widest + 4, canvas.width * 0.36).rounded(.up)
        let start = left + column + 8
        let end = canvas.width - left
        let span = end - start

        // Moments.
        struct Moment { var at: Int; var label: String? }
        var moments: [Moment] = []
        for arrow in spec.arrows ?? [] {
            guard let at = arrow.at else {
                throw FigureError.input("In `lanes` an arrow is a moment across every lane: give it `at` (0 to 100) and a `label`, and leave `from` and `to` out.")
            }
            guard (0...100).contains(at) else { throw FigureError.input("A moment stands `at` \(at): `at` runs from 0 to 100 across the timeline.") }
            moments.append(Moment(at: at, label: FigureGrid.said(arrow.label)))
        }
        let labelled = moments.contains { $0.label != nil }
        let top = canvas.top + (labelled ? 16 : 2)

        var y = top
        var lastRule = top
        for (index, box) in spec.boxes.enumerated() {
            let id = ids[index]
            let label = FigureGrid.said(box.label) ?? id
            guard let name = FigureFit.fit(label, nameStyle, width: column, floor: 8.4 * scale) else {
                throw FigureCanvas.tooLong("The label of lane `\(id)`", label, nameStyle.sized(8.4 * scale), room: column, width: spec.width)
            }
            var note: FigureFit?
            if let text = FigureGrid.said(box.note) {
                guard let fitted = FigureFit.fit(text, noteStyle, width: column, floor: 6.8 * scale, lines: 2) else {
                    throw FigureCanvas.tooLong("The note of lane `\(id)`", text, noteStyle.sized(6.8 * scale), room: column, width: spec.width, lines: 2)
                }
                note = fitted
            }
            let bars = box.bars ?? []
            guard !bars.isEmpty else {
                throw FigureError.input("Lane `\(id)` has no `bars`: give it at least one, each with a `label`, a `start` and an `end` (0 to 100).")
            }
            // Bars that overlap in time stand one under the other.
            var ends: [Int] = []
            var placed: [(bar: FigureBar, row: Int)] = []
            for bar in bars {
                guard (0...100).contains(bar.start), (0...100).contains(bar.end), bar.start < bar.end else {
                    throw FigureError.input("The bar \"\(bar.label)\" of lane `\(id)` runs from \(bar.start) to \(bar.end): `start` comes before `end`, and both are from 0 to 100.")
                }
                let row = ends.firstIndex { $0 <= bar.start } ?? ends.count
                if row == ends.count { ends.append(bar.end) } else { ends[row] = bar.end }
                placed.append((bar, row))
            }
            let words = 19.0 + (note.map { Double($0.lines.count) * 11 * scale + 4 } ?? 0)
            let content = max(Double(ends.count) * 20 - 5, words)
            let height = content + 14

            canvas.scene.texts.append(FigureTextMark(text: name.lines[0], x: left, y: y + 7 + 12, style: nameStyle.sized(name.size), anchor: .start,
                                                     fill: FigurePalette.ink, opacity: nil, owner: nil, what: "the label of lane `\(id)`"))
            if let note {
                var baseline = y + 7 + 12 + 15 * scale
                for line in note.lines {
                    canvas.scene.texts.append(FigureTextMark(text: line, x: left, y: baseline, style: noteStyle.sized(note.size), anchor: .start,
                                                             fill: FigurePalette.muted, opacity: nil, owner: nil, what: "the note of lane `\(id)`"))
                    baseline += 11 * scale
                }
            }
            for (number, item) in placed.enumerated() {
                let bar = item.bar
                let barID = "\(id)-\(number + 1)"
                let x = start + span * Double(bar.start) / 100, width = span * Double(bar.end - bar.start) / 100
                let rect = FigureRect(x: x, y: y + 7 + Double(item.row) * 20, width: width, height: 15)
                let text = bar.label.trimmingCharacters(in: .whitespacesAndNewlines)
                var size = barStyle.size
                if !text.isEmpty {
                    guard let fitted = FigureFit.fit(text, barStyle, width: width - 11, floor: 6.4) else {
                        let needed = Int(((FigureMeasure.width(text, barStyle.sized(6.4)) + 12) / span * 100).rounded(.up))
                        let holds = FigureFit.capacity(text, barStyle.sized(6.4), width: max(width - 11, 1))
                        throw FigureError.input("The bar \"\(text)\" of lane `\(id)` is \(bar.end - bar.start) long and its label needs \(needed): give it an `end` of \(min(100, bar.start + needed)) or more, or shorten the label to about \(holds) characters.")
                    }
                    size = fitted.size
                }
                let tone = bar.tone ?? .plain
                let look: (fill: String, stroke: String, dash: String?, ink: String)
                switch tone {
                case .plain: look = (FigurePalette.soft, FigurePalette.ink, nil, FigurePalette.ink)
                case .accent: look = (FigurePalette.box, FigurePalette.gold, nil, FigurePalette.ink)
                case .result: look = (FigurePalette.box, FigurePalette.green, nil, FigurePalette.ink)
                case .alert: look = (FigurePalette.box, FigurePalette.red, nil, FigurePalette.ink)
                case .quiet: look = (FigurePalette.box, FigurePalette.muted, "3 3", FigurePalette.muted)
                }
                canvas.scene.boxes.append(FigureBoxMark(id: barID, rect: rect, radius: 4, fill: look.fill, stroke: look.stroke, strokeWidth: 1.1, dash: look.dash))
                if !text.isEmpty {
                    canvas.scene.texts.append(FigureTextMark(text: text, x: x + 6, y: rect.y + 10.5, style: barStyle.sized(size), anchor: .start, fill: look.ink,
                                                             opacity: nil, owner: barID, what: "the label of the bar \"\(text)\" in lane `\(id)`"))
                }
            }
            lastRule = y + height
            let from = FigurePoint(start - 4, lastRule), to = FigurePoint(end, lastRule)
            canvas.scene.strokes.append(FigureStrokeMark(path: nil, line: (from, to), fill: nil, stroke: FigurePalette.edge, strokeWidth: 1, dash: nil, opacity: nil,
                                                         points: FigurePoint.along(from, to), joins: [], layer: .under, what: "the rule under lane `\(id)`"))
            y = lastRule + 4
        }

        for moment in moments {
            let x = start + span * Double(moment.at) / 100
            let from = FigurePoint(x, top - 2), to = FigurePoint(x, lastRule + 6)
            canvas.scene.strokes.append(FigureStrokeMark(path: nil, line: (from, to), fill: nil, stroke: FigurePalette.gold, strokeWidth: 1.2, dash: "3 3", opacity: nil,
                                                         points: FigurePoint.along(from, to), joins: [], layer: .under, what: "the moment at \(moment.at)"))
            guard let label = moment.label else { continue }
            var placed = false
            for place in [(x + 6, FigureAnchor.start), (x - 6, FigureAnchor.end)] {
                let mark = FigureTextMark(text: label, x: place.0, y: top - 6, style: markStyle, anchor: place.1, fill: FigurePalette.gold, opacity: nil,
                                          owner: nil, what: "the label \"\(label)\"")
                let room = mark.bounds.grown(2)
                guard room.minX >= 4, room.maxX <= canvas.width - 4 else { continue }
                if canvas.scene.texts.contains(where: { $0.bounds.intersects(room) }) { continue }
                canvas.scene.texts.append(mark)
                placed = true
                break
            }
            guard placed else {
                throw FigureError.input("The label \"\(label)\" of the moment at \(moment.at) has no room at the head of the timeline: shorten it, or move the moments apart.")
            }
        }
        try canvas.finish(bottom: lastRule + 6)
        return canvas.scene
    }
}
