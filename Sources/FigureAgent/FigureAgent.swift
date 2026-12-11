//  WHAT: A diagram for a post, drawn from a short description, as a Granite agent package. `draw` takes a title, a few
//        boxes and arrows and one of four layouts, places everything itself (`FigureLayouts`, in FigureCore), and writes
//        one SVG into `public/blog-assets/<slug>/`; `read` gives back the description a drawn figure carries; `check`
//        measures a post's figures again.
//  IN:   Input: the action, and for `draw` the post's slug, the figure's name, width and layout, its words, its boxes
//        and arrows, and whether it replaces the figure of its name. Beside it, from the host: the folder it works in
//        and the phase the call was made in.
//  OUT:  FigureResult: for `draw` the file, its size and the Markdown line that places it; for `read` the description;
//        for `check` each figure with what is wrong with it.
//  PIN:  THE MODEL SAYS WHAT, NEVER WHERE. A model cannot see a picture, so a figure it writes by hand overlaps and
//        overflows without its knowing. Here it gives words and structure; every coordinate comes from a measurement,
//        and a description that does not fit is refused with the words to shorten, before anything is written.
//  PIN:  NO MODEL, NO INTERNET. A call asks nothing of the host's model and nothing leaves the Mac.
//  PIN:  NOTHING WRITTEN WHILE A PLAN IS MADE. `read` and `check` are for every phase; `draw` in a phase that changes
//        nothing is refused as the call's to correct: it belongs in the plan as a step. A call there that names no
//        action is a `check`, unless it describes a figure (boxes, a layout, a title): that one is refused as the draw
//        it is.

import FigureCore
import Foundation
import GraniteAgents

/// What a call asks figure to do.
public enum FigureAction: String, Codable, CaseIterable, Sendable {
    case draw, read, check
}

public struct FigureAgent: GraniteAgentPackage {
    public struct Input: Codable, Sendable {
        /// What to do; left out, `draw` in a build and `check` while a plan is made.
        public var action: FigureAction?
        /// The post the figure belongs to.
        public var slug: String?
        /// The figure's file name, in kebab case, without its number.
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
        /// The folder the host works in: the site's.
        public var directory: String?

        public init(action: FigureAction? = nil, slug: String? = nil, name: String? = nil, width: FigureWidth? = nil, layout: FigureLayout? = nil,
                    title: String? = nil, alt: String? = nil, subtitle: String? = nil, footer: String? = nil, desc: String? = nil,
                    boxes: [FigureBox]? = nil, arrows: [FigureArrow]? = nil, replace: Bool? = nil, directory: String? = nil) {
            self.action = action; self.slug = slug; self.name = name; self.width = width; self.layout = layout; self.title = title
            self.alt = alt; self.subtitle = subtitle; self.footer = footer; self.desc = desc; self.boxes = boxes; self.arrows = arrows
            self.replace = replace; self.directory = directory
        }

        enum CodingKeys: String, CodingKey, CaseIterable {
            case action, slug, name, width, layout, title, alt, subtitle, footer, desc, boxes, arrows, replace, directory
        }

        /// The fields `draw` reads: every one but the action and the host's folder.
        static var drawn: [String] { CodingKeys.allCases.filter { $0 != .action && $0 != .directory }.map(\.rawValue) }

        var draft: FigureDraft {
            FigureDraft(slug: slug, name: name, width: width, layout: layout, title: title, alt: alt, subtitle: subtitle, footer: footer, desc: desc,
                        boxes: boxes, arrows: arrows, replace: replace)
        }
    }

    public typealias Event = FigureFrame
    public typealias Output = FigureResult
    /// Nothing made ahead of a call: the fonts and the XML reader are the system's.
    public typealias Compute = Void

    public static let word = "figure"
    public static let summary = "draws a diagram for a post from a short description (a title, boxes, arrows, one of four layouts): it measures every word, places everything itself and writes one SVG into public/blog-assets/<slug>/."
    public static let fields = [
        "action": "draw (write a figure), read (give back the description a drawn figure carries) or check (measure a post's figures again); left out, draw in a build and check while a plan is made",
        "slug": "the post's slug: the figure goes into public/blog-assets/<slug>/",
        "name": "the figure's file name in kebab case, without a number, like path-of-a-send; the next free two-digit number is put before it",
        "width": "float (320, beside the text; the default), medium (440, in the column) or wide (640, across it)",
        "layout": "flow (boxes in rows joined by arrows), compare (columns side by side, one per group), code (panels of code lines) or lanes (a timeline of bars)",
        "title": "the line at the figure's head, a few words",
        "alt": "one sentence saying what the figure shows, for a reader who cannot see it",
        "subtitle": "one short grey line under the title",
        "footer": "one or two short lines at the foot, the point of the figure in the author's words",
        "desc": "a longer description kept inside the file; the alt when left out",
        "boxes": "the figure's parts, in reading order. Each has `label` (one to three words) and may have `id` (a short word arrows name it by), `note` (one short line), `code` (one short line of code), `tone` (plain, accent for the part the figure is about, result for what comes out, alert for what goes wrong, quiet for optional). flow: `row` (boxes that share a row sit side by side; left out, each box is under the one before). compare: `group` (the heading of its column). code: `lines` (the panel's code, each under about 30 characters in a float). lanes: `bars`, each with `label`, `start` and `end` from 0 to 100 and a `tone`",
        "arrows": "the joins: `from` and `to` are box ids, `label` a word or two beside it, `kind` is arrow, dashed, line (no head) or same (an ≈ between neighbours). Left out in flow, each box points to the next. In lanes an arrow is a moment: `at` (0 to 100) and `label`",
        "replace": "true draws over the figure of the same name and keeps its number; without it a name that is taken is refused",
    ]
    public static let guide = """
        Use figure whenever a post needs a diagram: you say what is in it, and it measures every word, places every box \
        and arrow, writes public/blog-assets/<slug>/NN-name.svg and answers `markdown`, the exact line to paste into the \
        post. Never write a figure's SVG yourself and never give coordinates. Give `slug`, `name`, `layout`, `title`, \
        `alt` and `boxes`; keep every label to one to three words and every note to one short line. \
        flow, for steps: {"slug":"my-post","name":"path-of-a-send","layout":"flow","title":"The Path of a Send",\
        "alt":"A send passes through reduce to the state","boxes":[{"id":"send","code":"send(payload)","tone":"quiet"},\
        {"id":"reduce","label":"Reduce","note":"your function","tone":"accent"},{"id":"state","label":"State",\
        "tone":"result"}],"arrows":[{"from":"send","to":"reduce"},{"from":"reduce","to":"state","label":"always"}]}. \
        Boxes that share a `row` sit side by side. \
        compare, for two things with the same shape: {"layout":"compare","boxes":[{"id":"p","group":"Reducer",\
        "label":"Payload"},{"id":"r","group":"Reducer","label":"Reduce"},{"id":"i","group":"Agent","label":"Input"},\
        {"id":"n","group":"Agent","label":"Run"}],"arrows":[{"from":"p","to":"r"},{"from":"i","to":"n"},\
        {"from":"p","to":"i","kind":"same"}]} with slug, name, title and alt as before. \
        code, for before and after: {"layout":"code","boxes":[{"label":"UIKit","lines":["let field = UITextField()",\
        "view.addSubview(field)"]},{"label":"SwiftUI","tone":"accent","lines":["TextField(\\"Name\\", text: $name)"],\
        "note":"views within views"}]}; a line is never wrapped, so shorten a long one and end it with …. \
        lanes, for what happens over time, best at width wide: {"layout":"lanes","width":"wide","boxes":[{"label":".drop",\
        "note":"ignore this send","bars":[{"label":"run A","start":0,"end":80},{"label":"B, dropped","start":35,\
        "end":55,"tone":"quiet"}]}],"arrows":[{"at":35,"label":"second send"}]}. \
        A refusal says which words do not fit and about how many characters do, or which box to move: change only that \
        and call again. To change a figure that is there, call {"action":"read","slug":…,"name":…}, edit the `spec` it \
        answers, and draw it with "replace":true. {"action":"check","slug":…} measures a post's figures again and \
        changes nothing. While a plan is made nothing is drawn: put the figure in the plan as a step.
        """
    public static let phases: [AgentPhase] = [.sourcing, .strategizing, .craft, .test]
    public static let makes = [AgentMake(kind: "figure", what: "an SVG diagram for a post, drawn from a description it carries inside it",
                                         into: ["public/blog-assets/*"], never: "a figure of another name: a taken name is drawn over only when the call says `replace`")]
    public static let actions = [
        AgentAction.acts("draw", reads: Input.drawn, required: ["slug", "name", "layout", "title", "alt", "boxes"],
                         gives: ["markdown", "width", "height"], makes: ["figure"], defaultIn: [.craft, .test]),
        AgentAction.looks("read", reads: ["slug", "name"], required: ["slug", "name"], gives: ["figure", "spec"]),
        AgentAction.looks("check", reads: ["slug"], gives: ["checked", "sound", "figures"], defaultIn: [.sourcing, .strategizing]),
    ]

    public static func output(from events: [FigureFrame]) -> FigureResult? { events.compactMap(\.result).last }

    public init() {}

    public func run(_ input: Input, context: Context) -> AsyncThrowingStream<FigureFrame, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    continuation.yield(.answered(try Self.perform(input, host: context.host)))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// The action a call does: the one it names; else `check` while the host gathers or plans, `draw` otherwise. A
    /// call that names none and describes a figure all the same is a `draw` in any phase, so that while a plan is made
    /// it is refused as one, never answered as a `check` its caller did not ask for.
    static func action(_ input: Input, phase: AgentPhase?) -> FigureAction {
        if let action = input.action { return action }
        if let phase, !phase.changes, input.boxes == nil, input.layout == nil, input.title == nil { return .check }
        return .draw
    }

    /// One call: done in the host's folder, and answered.
    static func perform(_ input: Input, host: AgentHost) throws -> FigureResult {
        let folder = folder(input.directory ?? host.directory)
        switch action(input, phase: host.phase) {
        case .draw:
            if let phase = host.phase, !phase.changes {
                throw AgentRefusal(.call, "`draw` writes a figure, and nothing is written while the host \(phase == .sourcing ? "gathers" : "plans"): put the figure in the plan as a step and draw it when the step is carried out; `read` and `check` are for now.")
            }
            let drawn = try Figures.draw(input.draft, in: folder)
            host.note("drew \(drawn.path) · \(drawn.width)×\(drawn.height)")
            return FigureResult(drawn, title: drawn.spec.title, preview: host.phase != nil)
        case .read:
            guard let slug = said(input.slug), let name = said(input.name) else {
                throw FigureError.input("`read` needs `slug` and `name`: the post's slug and the figure's name, with or without its number.")
            }
            let read = try Figures.read(slug: slug, name: name, in: folder)
            return FigureResult(read: read.spec, figure: read.path)
        case .check:
            let slug = said(input.slug)
            let reports = try Figures.check(slug: slug, in: folder)
            host.note("checked \(reports.count) figure\(reports.count == 1 ? "" : "s")")
            return FigureResult(checked: reports, of: slug)
        }
    }

    private static func said(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    /// The folder the call works in: the host's, or the process's when there is none.
    static func folder(_ directory: String?) -> URL {
        let path = directory.map { ($0 as NSString).expandingTildeInPath } ?? FileManager.default.currentDirectoryPath
        return URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
    }
}
