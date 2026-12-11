//  WHAT: `code`: panels of code side by side, one per box. Each panel has its heading (the box's `label`), its `lines`
//        in monospace at the largest size at which the longest fits, and a line under them (`note`) in gold.
//  PIN:  A LINE IS NEVER WRAPPED OR CUT. Code that is broken where its author did not break it reads as other code, so
//        a line too long at the smallest size is refused with how many characters a line holds; whoever describes the
//        figure shortens it and ends it with … as the author would.
//  PIN:  COMMENTS ARE GREY. A line that starts `//` or `/*` or `# ` is drawn muted, so a panel has two voices without
//        the description saying which line is which.

import Foundation

enum CodeLayout {
    /// How many panels stand side by side.
    static func across(_ width: FigureWidth) -> Int { width == .float ? 2 : 3 }

    static let most = 26

    static func scene(_ spec: FigureSpec) throws -> FigureScene {
        var canvas = try FigureCanvas(spec)
        let scale = canvas.scale
        let ids = try FigureGrid.ids(spec.boxes)
        if let arrows = spec.arrows, !arrows.isEmpty {
            throw FigureError.input("`code` draws panels of code and no arrows: leave `arrows` out, or say the step between them in the `subtitle` or a panel's `note`.")
        }
        let limit = across(spec.width)
        guard spec.boxes.count <= limit else {
            throw FigureError.input("There are \(spec.boxes.count) panels and `\(spec.width.rawValue)` holds \(limit) side by side: use fewer\(spec.width == .wide ? "" : ", or a wider `width`").")
        }

        let room = canvas.width - FigureCanvas.margin * 2
        let gap = 8.0
        let width = ((room - gap * Double(spec.boxes.count - 1)) / Double(spec.boxes.count)).rounded(.down)
        // Eight in from the left, as the family's panels are, and ten clear on the right.
        let inner = width - 18

        struct Panel {
            var heading: FigureFit?
            var lines: [String]
            var size: Double
            var pitch: Double
            var note: FigureFit?
            var height: Double
            var headRoom: Double
        }
        let headingStyle = FigureStyle(.sans, 9 * scale, bold: true, spacing: 0.08)
        let noteStyle = FigureStyle(.sans, 8 * scale, bold: true)
        var panels: [Panel] = []
        for (index, box) in spec.boxes.enumerated() {
            let id = ids[index]
            var lines = (box.lines ?? []).map { line -> String in
                var text = line.replacingOccurrences(of: "\t", with: "  ")
                while text.last == " " { text.removeLast() }
                return text
            }
            while lines.last?.isEmpty == true { lines.removeLast() }
            guard !lines.isEmpty else {
                throw FigureError.input("In `code` each box is a panel and gives its `lines`, and box `\(id)` has none: give it the lines of code to show.")
            }
            guard lines.count <= most else {
                throw FigureError.input("Panel `\(id)` has \(lines.count) lines and a panel holds \(most): show the lines that matter and stand … for the rest.")
            }
            // The largest size at which the longest line fits.
            let floor = 6 * scale
            var size = 7.4 * scale
            let longest = lines.enumerated().max { FigureMeasure.width($0.element, FigureStyle(.mono, floor)) < FigureMeasure.width($1.element, FigureStyle(.mono, floor)) }!
            while size > floor + 0.001, FigureMeasure.width(longest.element, FigureStyle(.mono, size)) > inner { size -= 0.2 }
            size = max(floor, (size * 10).rounded() / 10)
            guard FigureMeasure.width(longest.element, FigureStyle(.mono, size)) <= inner else {
                let holds = Int(inner / FigureMeasure.width("0", FigureStyle(.mono, floor)))
                var ways = ["shorten it and end it with …"]
                if spec.boxes.count > 1 { ways.append("show fewer panels") }
                if spec.width != .wide { ways.append("use a wider `width`") }
                throw FigureError.input("Line \(longest.offset + 1) of panel `\(id)` is \(longest.element.count) characters and a line there holds \(holds) at `\(spec.width.rawValue)`: \(FigureCanvas.listed(ways)).")
            }
            var heading: FigureFit?
            if let label = FigureGrid.said(box.label) {
                guard let fitted = FigureFit.fit(label.uppercased(), headingStyle, width: inner, floor: 7.4 * scale) else {
                    throw FigureCanvas.tooLong("The label of panel `\(id)`", label, headingStyle.sized(7.4 * scale), room: inner, width: spec.width, drawn: label.uppercased())
                }
                heading = fitted
            }
            var note: FigureFit?
            if let text = FigureGrid.said(box.note) {
                guard let fitted = FigureFit.fit(text, noteStyle, width: inner, floor: 6.8 * scale, lines: 2) else {
                    throw FigureCanvas.tooLong("The note of panel `\(id)`", text, noteStyle.sized(6.8 * scale), room: inner, width: spec.width, lines: 2)
                }
                note = fitted
            }
            let pitch = ((size * 1.76) * 10).rounded() / 10
            let headRoom = heading == nil ? 12.0 : 26 * scale
            let noteRoom = note.map { 12 + Double($0.lines.count) * 11 * scale } ?? 4
            let height = headRoom + Double(lines.count) * pitch + 4 + noteRoom
            panels.append(Panel(heading: heading, lines: lines, size: size, pitch: pitch, note: note, height: height, headRoom: headRoom))
        }

        let height = (panels.map(\.height).max() ?? 0).rounded(.up)
        let top = canvas.top
        for (index, panel) in panels.enumerated() {
            let id = ids[index]
            let x = (FigureCanvas.margin + Double(index) * (width + gap)).rounded()
            let outline = (spec.boxes[index].tone ?? .plain).outline
            canvas.scene.boxes.append(FigureBoxMark(id: id, rect: FigureRect(x: x, y: top, width: width, height: height), radius: 9, fill: FigurePalette.box,
                                                    stroke: outline.stroke, strokeWidth: outline.width, dash: outline.dash))
            if let heading = panel.heading {
                canvas.scene.texts.append(FigureTextMark(text: heading.lines[0], x: x + width / 2, y: top + 18 * scale, style: headingStyle.sized(heading.size),
                                                         anchor: .middle, fill: FigurePalette.ink, opacity: nil, owner: id, what: "the label of panel `\(id)`"))
            }
            var y = top + panel.headRoom + panel.pitch * 0.8
            for (number, line) in panel.lines.enumerated() {
                defer { y += panel.pitch }
                guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                let comment = trimmed.hasPrefix("//") || trimmed.hasPrefix("/*") || trimmed.hasPrefix("# ")
                canvas.scene.texts.append(FigureTextMark(text: line, x: x + 8, y: y, style: FigureStyle(.mono, panel.size), anchor: .start,
                                                         fill: comment ? FigurePalette.muted : FigurePalette.ink, opacity: nil, owner: id,
                                                         what: "line \(number + 1) of panel `\(id)`"))
            }
            if let note = panel.note {
                var baseline = top + height - 9 - Double(note.lines.count - 1) * 11 * scale
                for line in note.lines {
                    canvas.scene.texts.append(FigureTextMark(text: line, x: x + width / 2, y: baseline, style: noteStyle.sized(note.size), anchor: .middle,
                                                             fill: FigurePalette.gold, opacity: nil, owner: id, what: "the note of panel `\(id)`"))
                    baseline += 11 * scale
                }
            }
        }
        try canvas.finish(bottom: top + height)
        return canvas.scene
    }
}
