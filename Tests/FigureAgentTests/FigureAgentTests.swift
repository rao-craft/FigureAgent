import FigureTestSupport
import Foundation
import GraniteAgents
import XCTest
@testable import FigureAgent
@testable import FigureCore

/// Figure is found the way an app finds it, declares what Granite holds it to, and a call draws a figure into the
/// site's `public/blog-assets/<slug>/`, reads one back, or measures a post's figures again; while a plan is made it
/// writes nothing.
final class FigureAgentTests: XCTestCase {
    private var site: URL!

    override func setUpWithError() throws {
        site = try Specs.site()
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: site)
    }

    /// A call as a model writes it: the draft's JSON, with whatever the test adds or takes away.
    private func input(_ draft: FigureDraft, _ more: [String: Any] = [:], without: [String] = []) throws -> [String: Any] {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(draft)) as? [String: Any])
        for (key, value) in more { object[key] = value }
        for key in without { object[key] = nil }
        return object
    }

    private func answer(_ input: [String: Any], host: AgentHost) async throws -> Data {
        try await AnyAgentPackage(FigureAgent.self).perform(try JSONSerialization.data(withJSONObject: input), host: host)
    }

    private func call(_ input: [String: Any], host: AgentHost) async throws -> FigureResult {
        try JSONDecoder().decode(FigureResult.self, from: try await answer(input, host: host))
    }

    private func object(_ input: [String: Any], host: AgentHost) async throws -> [String: Any] {
        let data = try await answer(input, host: host)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func host(_ phase: AgentPhase? = .craft) -> AgentHost {
        AgentHost(directory: site.path, phase: phase)
    }

    // MARK: What it declares

    func testTheRecordIsFoundWithNothingListed() throws {
        let figure = try XCTUnwrap(GraniteRoster.discovered().package("figure"))
        XCTAssertEqual(figure.module, "FigureAgent")
        XCTAssertEqual(figure.summary, FigureAgent.summary)
    }

    func testTheDeclarationKeepsGranitesRules() {
        XCTAssertEqual(AgentActionCheck.problems(of: FigureAgent.self), [])
    }

    func testTheSchemaIsWhatAModelIsShown() {
        let figure = AnyAgentPackage(FigureAgent.self)
        let tone = GraniteSchema.choice(["plain", "accent", "result", "alert", "quiet"])
        let bar = GraniteSchema.object([
            .init(name: "label", schema: .string, required: true),
            .init(name: "start", schema: .integer, required: true),
            .init(name: "end", schema: .integer, required: true),
            .init(name: "tone", schema: tone, required: false),
        ])
        let box = GraniteSchema.object([
            .init(name: "id", schema: .string, required: false),
            .init(name: "label", schema: .string, required: false),
            .init(name: "note", schema: .string, required: false),
            .init(name: "code", schema: .string, required: false),
            .init(name: "row", schema: .integer, required: false),
            .init(name: "group", schema: .string, required: false),
            .init(name: "tone", schema: tone, required: false),
            .init(name: "lines", schema: .array(.string), required: false),
            .init(name: "bars", schema: .array(bar), required: false),
        ])
        let arrow = GraniteSchema.object([
            .init(name: "from", schema: .string, required: false),
            .init(name: "to", schema: .string, required: false),
            .init(name: "label", schema: .string, required: false),
            .init(name: "kind", schema: .choice(["arrow", "dashed", "line", "same"]), required: false),
            .init(name: "at", schema: .integer, required: false),
        ])
        XCTAssertEqual(figure.schema, .object([
            .init(name: "action", schema: .choice(["draw", "read", "check"]), required: false),
            .init(name: "slug", schema: .string, required: false),
            .init(name: "name", schema: .string, required: false),
            .init(name: "width", schema: .choice(["float", "medium", "wide"]), required: false),
            .init(name: "layout", schema: .choice(["flow", "compare", "code", "lanes"]), required: false),
            .init(name: "title", schema: .string, required: false),
            .init(name: "alt", schema: .string, required: false),
            .init(name: "subtitle", schema: .string, required: false),
            .init(name: "footer", schema: .string, required: false),
            .init(name: "desc", schema: .string, required: false),
            .init(name: "boxes", schema: .array(box), required: false),
            .init(name: "arrows", schema: .array(arrow), required: false),
            .init(name: "replace", schema: .boolean, required: false),
            .init(name: "directory", schema: .string, required: false),
        ]))
        XCTAssertTrue(figure.takesDirectory, "the host fills the folder it works in")
    }

    func testEveryFieldAModelIsShownIsDescribed() {
        let shown = Set(AnyAgentPackage(FigureAgent.self).schema.fields.map(\.name)).subtracting(["directory"])
        XCTAssertEqual(Set(FigureAgent.fields.keys), shown)
        XCTAssertFalse(FigureAgent.guide.contains("\n"), "one paragraph")
        for layout in FigureLayout.allCases {
            XCTAssertTrue(FigureAgent.guide.contains("\"layout\":\"\(layout.rawValue)\""), "the guide shows a \(layout.rawValue)")
        }
    }

    func testItIsForPlansAndBuildsAndAsksForNothing() {
        let figure = AnyAgentPackage(FigureAgent.self)
        XCTAssertEqual(figure.phases, [.sourcing, .strategizing, .craft, .test])
        XCTAssertEqual(figure.requires, [], "no internet: nothing leaves the Mac")
        XCTAssertEqual(figure.makes.map(\.kind), ["figure"])
        XCTAssertEqual(figure.makes.first?.into, ["public/blog-assets/*"])
        XCTAssertEqual(FigureAgent.actions.map(\.name), FigureAction.allCases.map(\.rawValue))
        XCTAssertEqual(FigureAgent.actions.map(\.effect), [.acts, .looks, .looks])
    }

    // MARK: draw

    func testADrawWritesTheFigureAndAnswersTheLineThatPlacesIt() async throws {
        let result = try await call(try input(Specs.flow), host: host())
        XCTAssertEqual(result.action, "draw")
        XCTAssertEqual(result.path, "public/blog-assets/tidewater/01-path-of-a-bell.svg")
        XCTAssertEqual(result.paths, ["public/blog-assets/tidewater/01-path-of-a-bell.svg"])
        XCTAssertEqual(result.markdown, "![A bell is rung, heard at the harbor wall, and counted into the tide table](/blog-assets/tidewater/01-path-of-a-bell.svg \"float-right\")")
        XCTAssertEqual(result.width, 320)
        XCTAssertGreaterThan(try XCTUnwrap(result.height), 150)
        XCTAssertEqual(result.made, [AgentMade(kind: "figure", name: "01-path-of-a-bell.svg", path: "public/blog-assets/tidewater/01-path-of-a-bell.svg", state: .written)])
        XCTAssertEqual(result.expected, [AgentExpected(kind: "figure", name: "01-path-of-a-bell.svg")])
        XCTAssertEqual(result.interactions, [.preview(["public/blog-assets/tidewater/01-path-of-a-bell.svg"], title: "The Path of a Bell")])
        let line = try XCTUnwrap(result.markdown)
        XCTAssertTrue(result.notes.contains { $0.contains(line) }, "\(result.notes)")
        let svg = try String(contentsOf: site.appendingPathComponent(try XCTUnwrap(result.path)), encoding: .utf8)
        XCTAssertTrue(svg.contains("<title>The Path of a Bell</title>"))
        XCTAssertTrue(svg.contains("height=\"\(try XCTUnwrap(result.height))\""))
    }

    func testEveryLayoutIsDrawnThroughTheAgent() async throws {
        var paths: [String] = []
        for (name, draft) in Specs.all {
            let result = try await call(try input(draft), host: host())
            XCTAssertEqual(result.width, Int((draft.width ?? .float).pixels), name)
            paths.append(try XCTUnwrap(result.path))
        }
        XCTAssertEqual(paths, ["01-path-of-a-bell", "02-bell-and-lamp", "03-two-spellings", "04-two-tides"].map { "public/blog-assets/tidewater/\($0).svg" })
        let checked = try await call(["action": "check", "slug": "tidewater"], host: host())
        XCTAssertEqual([checked.checked, checked.sound], [4, 4])
    }

    func testTheAnswerSaysItsActionAndTheStandard() async throws {
        let drawn = try await object(try input(Specs.code), host: host())
        XCTAssertEqual(drawn["action"] as? String, "draw")
        XCTAssertEqual(drawn["format"] as? String, "granite-answer/1")
        XCTAssertEqual((drawn["agent"] as? [String: Any])?["word"] as? String, "figure", "stamped by the runner")
        XCTAssertNil(drawn["spec"], "a draw answers what it made, not what it was told")
        let checked = try await object(["action": "check"], host: host(.sourcing))
        XCTAssertEqual(checked["action"] as? String, "check")
        XCTAssertNil(checked["markdown"])
    }

    func testWithNoActionItDrawsInABuildAndChecksWhileAPlanIsMade() async throws {
        let built = try await call(try input(Specs.flow), host: host(.craft))
        XCTAssertEqual(built.action, "draw")
        let planned = try await call(["slug": "tidewater"], host: host(.strategizing))
        XCTAssertEqual(planned.action, "check")
        XCTAssertEqual(planned.checked, 1)
        let turn = try await call(try input(Specs.compare), host: host(nil))
        XCTAssertEqual(turn.action, "draw", "a host with no phase is a turn that may change things")
        XCTAssertEqual(turn.interactions, [], "and has no page to show a preview on")
    }

    func testATakenNameIsDrawnOverOnlyWhenTheCallSaysReplace() async throws {
        _ = try await call(try input(Specs.flow), host: host())
        await assertRefused(try input(Specs.flow), host: host(), .input, saying: "`replace`")
        let again = try await call(try input(Specs.flow, ["replace": true, "title": "The Path of One Bell"]), host: host())
        XCTAssertEqual(again.path, "public/blog-assets/tidewater/01-path-of-a-bell.svg", "it keeps its number")
        XCTAssertEqual(again.made.first?.state, .rewritten)
        let svg = try String(contentsOf: site.appendingPathComponent("public/blog-assets/tidewater/01-path-of-a-bell.svg"), encoding: .utf8)
        XCTAssertTrue(svg.contains("<title>The Path of One Bell</title>"))
    }

    // MARK: read and check

    func testAReadGivesBackTheDescriptionADrawTakesAgain() async throws {
        _ = try await call(try input(Specs.lanes), host: host())
        let read = try await call(["action": "read", "slug": "tidewater", "name": "two-tides"], host: host(.strategizing))
        XCTAssertEqual(read.action, "read")
        XCTAssertEqual(read.figure, "public/blog-assets/tidewater/01-two-tides.svg")
        XCTAssertEqual(read.spec, try Specs.lanes.spec())
        XCTAssertEqual(read.paths, [], "it looked: it names no file as its own")
        XCTAssertEqual(read.made, [])
        XCTAssertNil(read.path)

        // The description it answers, changed and given back with `replace`, draws the figure again in its place.
        var spec = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(try XCTUnwrap(read.spec))) as? [String: Any])
        spec["title"] = "A Third Tide"
        spec["replace"] = true
        let redrawn = try await call(spec, host: host())
        XCTAssertEqual(redrawn.path, "public/blog-assets/tidewater/01-two-tides.svg")
        XCTAssertEqual(redrawn.made.first?.state, .rewritten)
        let numbered = try await call(["action": "read", "slug": "tidewater", "name": "01-two-tides.svg"], host: host())
        XCTAssertEqual(numbered.spec?.title, "A Third Tide")
    }

    func testACheckMeasuresAPostsFiguresAndWritesNothing() async throws {
        _ = try await call(try input(Specs.flow), host: host())
        let folder = site.appendingPathComponent("public/blog-assets/tidewater")
        let wide = ##"<text class="s" x="300" y="80" font-size="9" fill="#14140E" text-anchor="start">the keeper climbs the tower</text>"##
        try Specs.byHand(extra: wide).write(to: folder.appendingPathComponent("02-too-wide.svg"), atomically: true, encoding: .utf8)
        let before = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()

        let result = try await call(["action": "check", "slug": "tidewater"], host: host(.sourcing))
        XCTAssertEqual(result.action, "check")
        XCTAssertEqual([result.checked, result.sound], [2, 1])
        XCTAssertEqual(result.figures?.map(\.file), ["public/blog-assets/tidewater/01-path-of-a-bell.svg", "public/blog-assets/tidewater/02-too-wide.svg"])
        XCTAssertEqual(result.figures?.map(\.drawn), ["figure", "hand"])
        XCTAssertEqual(result.figures?[0].findings, [])
        XCTAssertTrue(result.figures?[1].findings.first?.contains("outside the picture") == true, "\(String(describing: result.figures))")
        XCTAssertEqual(result.paths, [])
        XCTAssertEqual(result.made, [])
        XCTAssertTrue(result.notes.first?.contains("1 with findings (public/blog-assets/tidewater/02-too-wide.svg)") == true, "\(result.notes)")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(), before)

        let every = try await call(["action": "check"], host: host(.test))
        XCTAssertEqual(every.checked, 2, "with no slug, every post's")
        await assertRefused(["action": "check", "slug": "no-such-post"], host: host(), .input, saying: "no figure has been drawn for that post")
    }

    // MARK: Refusals

    func testNothingIsDrawnWhileAPlanIsMade() async throws {
        for phase in [AgentPhase.sourcing, .strategizing] {
            await assertRefused(try input(Specs.flow, ["action": "draw"]), host: host(phase), .call, saying: "put the figure in the plan as a step")
            // A description with no action is the draw it reads as, not a check its caller would take for a figure drawn.
            await assertRefused(try input(Specs.flow), host: host(phase), .call, saying: "put the figure in the plan as a step")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: site.appendingPathComponent("public/blog-assets").path), "nothing was written")
    }

    func testADescriptionWithPartsMissingIsRefusedWithEachOfThem() async throws {
        // Granite holds a named action to its required fields at the door, one at a time; a call that names none
        // reaches the agent, which lists every missing field in one sentence.
        await assertRefused(["action": "draw", "slug": "tidewater"], host: host(), .input, saying: "`draw` requires `name`")
        await assertRefused(["slug": "tidewater", "boxes": [["label": "Bell"]]], host: host(), .input, saying: "`name`")
        await assertRefused(["slug": "tidewater", "boxes": [["label": "Bell"]]], host: host(), .input, saying: "`alt`")
        await assertRefused(["action": "read", "slug": "tidewater"], host: host(), .input, saying: "`name`")
    }

    func testWordsThatDoNotFitAreRefusedWithHowManyDo() async throws {
        var draft = Specs.flow
        draft.title = "The Path of a Bell From the Tower to the Harbor Wall and On to the Tide Table of the Town"
        await assertRefused(try input(draft), host: host(), .input, saying: "shorten it to about")
        XCTAssertFalse(FileManager.default.fileExists(atPath: site.appendingPathComponent("public/blog-assets").path), "refused before anything was written")
    }

    func testAValueOutsideAFieldsChoicesIsTheInputsToCorrect() async throws {
        await assertRefused(try input(Specs.flow, ["layout": "spiral"]), host: host(), .input, saying: "layout")
        await assertRefused(try input(Specs.flow, ["action": "erase"]), host: host(), .input, saying: "action")
    }

    func testAFigureThatIsNotThereAndOneDrawnByHandAreRefusedOnRead() async throws {
        await assertRefused(["action": "read", "slug": "tidewater", "name": "path-of-a-bell"], host: host(), .input, saying: "tidewater")
        let folder = site.appendingPathComponent("public/blog-assets/tidewater")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Specs.byHand().write(to: folder.appendingPathComponent("01-a-bell.svg"), atomically: true, encoding: .utf8)
        await assertRefused(["action": "read", "slug": "tidewater", "name": "a-bell"], host: host(), .input, saying: "drawn by hand")
    }

    func testAFolderThatIsNoSiteIsRefused() async throws {
        let bare = FileManager.default.temporaryDirectory.appendingPathComponent("figure-bare-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: bare, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bare) }
        await assertRefused(try input(Specs.flow), host: AgentHost(directory: bare.path, phase: .craft), .input, saying: "public")
    }

    private func assertRefused(_ input: [String: Any], host: AgentHost, _ kind: AgentRefusal.Kind, saying: String, line: UInt = #line) async {
        do {
            _ = try await call(input, host: host)
            XCTFail("the call answered", line: line)
        } catch {
            guard let refusal = AgentRefusal.of(error) else { return XCTFail("a fault, not a refusal: \(error)", line: line) }
            XCTAssertEqual(refusal.kind, kind, "\(refusal.reasons)", line: line)
            XCTAssertTrue(refusal.reasons.joined().contains(saying), "\(refusal.reasons)", line: line)
        }
    }
}
