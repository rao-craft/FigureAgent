import FigureCore
import Foundation
import GraniteAgents

/// What a figure call answers, by the action it did (`granite-answer/1`, held by Granite to the action).
/// `draw`: the file (`path`, `paths`, `made`, `expected`), its size, and `markdown`, the line that places it in the post.
/// `read`: the `figure` read and the `spec` it carries; nothing written, so no `paths`.
/// `check`: how many figures were `checked`, how many are `sound`, and each of the `figures` with its findings.
public struct FigureResult: AgentAnswer, Equatable {
    public var action: String
    /// The figure drawn, relative to the host's folder.
    public var path: String?
    public var paths: [String]
    /// `draw`: the line to paste into the post where the figure stands.
    public var markdown: String?
    /// `draw`: the figure's size, in CSS pixels.
    public var width: Int?
    public var height: Int?
    /// `read`: the figure read, relative to the host's folder.
    public var figure: String?
    /// `read`: the description it carries, which `draw` takes back as it is.
    public var spec: FigureSpec?
    /// `check`: how many figures were measured, and how many have no finding.
    public var checked: Int?
    public var sound: Int?
    /// `check`: each figure, with what is wrong with it.
    public var figures: [FigureReport]?
    public var notes: [String]
    public var made: [AgentMade]
    public var expected: [AgentExpected]
    public var interactions: [AgentInteraction]

    /// A figure drawn.
    init(_ drawn: Figures.Drawn, title: String, preview: Bool) {
        action = FigureAction.draw.rawValue
        path = drawn.path
        paths = [drawn.path]
        markdown = drawn.markdown
        width = drawn.width
        height = drawn.height
        notes = drawn.notes + ["Paste this line into the post where the figure stands: \(drawn.markdown)"]
        made = [AgentMade(kind: "figure", name: drawn.file, path: drawn.path, state: drawn.replaced ? .rewritten : .written)]
        expected = [AgentExpected(kind: "figure", name: drawn.file)]
        interactions = preview ? [.preview([drawn.path], title: title)] : []
    }

    /// A figure's description read.
    init(read spec: FigureSpec, figure: String) {
        action = FigureAction.read.rawValue
        paths = []
        self.figure = figure
        self.spec = spec
        notes = ["Read the description \(figure) carries: change what you need in `spec` and call `draw` with its fields and `replace` true."]
        made = []
        expected = []
        interactions = []
    }

    /// A post's figures (or every post's) measured again.
    init(checked reports: [FigureReport], of slug: String?) {
        action = FigureAction.check.rawValue
        paths = []
        checked = reports.count
        let unsound = reports.filter { !$0.findings.isEmpty }
        sound = reports.count - unsound.count
        figures = reports
        let place = slug.map { "\(Figures.assets)/\($0)" } ?? Figures.assets
        if reports.isEmpty {
            notes = ["\(place) holds no figures."]
        } else if unsound.isEmpty {
            notes = ["\(reports.count) figure\(reports.count == 1 ? "" : "s") in \(place) measured again: all sound."]
        } else {
            notes = ["\(reports.count) figure\(reports.count == 1 ? "" : "s") in \(place) measured again: \(unsound.count) with findings (\(unsound.map(\.file).joined(separator: ", ")))."]
        }
        made = []
        expected = []
        interactions = []
    }
}
