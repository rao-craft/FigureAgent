import FigureTestSupport
import Foundation
import GraniteAgents
import XCTest
@testable import FigureAgent
@testable import FigureCore

/// The package installed as Craft installs it (Granite's `AgentInstaller`: a runner of one executable, built in
/// release) and called over the wire in a process of its own. Gated (`FIGURE_BUILD=1`): a build takes a minute.
final class FigureBuildTests: XCTestCase {
    func testTheInstalledRunnerAnswersOverTheWire() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FIGURE_BUILD"] == "1", "set FIGURE_BUILD=1 to install and run the agent")
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let shelf = try Self.folder()
        // A copy, as Craft installs from a clone: `swift test` holds this package's own folder, and the installer's
        // `swift package dump-package` there would wait on it for good.
        let source = try Self.folder().appendingPathComponent("FigureAgent")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        for item in ["Package.swift", "Package.resolved", "Sources", "Tests"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent(item), to: source.appendingPathComponent(item))
        }
        let installation = try await AgentInstaller(folder: shelf).install(.path(source.path))
        XCTAssertEqual(installation.name, "FigureAgent")
        let executable = AgentShelf(folder: shelf).executable(of: installation)

        // What it declares rides its entry, and keeps its declaration (the installer checked as much before it shelved it).
        let entries = try await AgentProcess(executable: executable).describe()
        XCTAssertEqual(entries.map(\.word), ["figure"])
        XCTAssertEqual(entries[0].phases, [.sourcing, .strategizing, .craft, .test], "where it is available rides its entry")
        XCTAssertNil(entries[0].requires, "it requires nothing of the machine: no internet")
        XCTAssertEqual(entries[0].actions?.map(\.name), FigureAction.allCases.map(\.rawValue))
        XCTAssertEqual(entries[0].output?.fields.map(\.name), AnyAgentPackage(FigureAgent.self).output.fields.map(\.name))
        XCTAssertEqual(AgentActionCheck.problems(entries[0]), [])

        let site = try Specs.site()
        let agent = AgentProcess(executable: executable)
        let call = try JSONEncoder().encode(Specs.flow)

        // A draw over the wire writes the figure in the host's folder and answers the line that places it.
        let drawn = try JSONDecoder().decode(FigureResult.self, from: try await agent.perform(word: "figure", input: call, host: AgentHost(directory: site.path, phase: .craft)))
        XCTAssertEqual(drawn.action, "draw")
        XCTAssertEqual(drawn.path, "public/blog-assets/tidewater/01-path-of-a-bell.svg")
        XCTAssertEqual(drawn.markdown, "![A bell is rung, heard at the harbor wall, and counted into the tide table](/blog-assets/tidewater/01-path-of-a-bell.svg \"float-right\")")
        let file = site.appendingPathComponent("public/blog-assets/tidewater/01-path-of-a-bell.svg")
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        // The runner measures with the fonts this process does, so the figure it drew is the one drawn here.
        let here = try Specs.site()
        _ = try Figures.draw(Specs.flow, in: here)
        XCTAssertEqual(try Data(contentsOf: file), try Data(contentsOf: here.appendingPathComponent("public/blog-assets/tidewater/01-path-of-a-bell.svg")))

        // A host that cannot link the package makes it a described one from that entry, as Craft's roster does, and
        // holds each call and each answer again at that package's own door.
        guard case .package(let described) = entries[0].rosterEntry(perform: { input, host in try await agent.perform(word: "figure", input: input, host: host) }) else {
            return XCTFail("a package's entry describes a package")
        }
        let read = try JSONDecoder().decode(FigureResult.self, from: try await described.perform(Data(#"{"action": "read", "slug": "tidewater", "name": "path-of-a-bell"}"#.utf8),
                                                                                                host: AgentHost(directory: site.path, phase: .strategizing)))
        XCTAssertEqual(read.spec, try Specs.flow.spec())
        do {
            _ = try await described.perform(Data(#"{"action": "read", "slug": "tidewater"}"#.utf8), host: AgentHost(directory: site.path, phase: .craft))
            XCTFail("a `read` with no `name` reached the runner")
        } catch {
            XCTAssertEqual(AgentRefusal.of(error), AgentRefusal(.input, ["`read` requires `name`: the call left it out"]), "\(error)")
        }

        // The phase a call was made in crosses the wire on the host's offer, and the agent answers for it.
        let planned = try JSONDecoder().decode(FigureResult.self, from: try await agent.perform(word: "figure", input: Data(#"{"slug": "tidewater"}"#.utf8),
                                                                                               host: AgentHost(directory: site.path, phase: .strategizing)))
        XCTAssertEqual(planned.action, "check")
        XCTAssertEqual([planned.checked, planned.sound], [1, 1])

        // A refusal crosses the wire as its kind, with its reasons.
        do {
            _ = try await agent.perform(word: "figure", input: try JSONEncoder().encode(Specs.compare), host: AgentHost(directory: site.path, phase: .strategizing))
            XCTFail("drew while a plan was written")
        } catch AgentRemoteError.refused(_, let refusal, _) {
            XCTAssertEqual(refusal.kind, .call)
            XCTAssertTrue(refusal.reasons.first?.contains("put the figure in the plan as a step") == true, "\(refusal)")
        }
        do {
            _ = try await agent.perform(word: "figure", input: call, host: AgentHost(directory: site.path, phase: .craft))
            XCTFail("drew over a figure of the same name")
        } catch AgentRemoteError.refused(_, let refusal, _) {
            XCTAssertEqual(refusal.kind, .input)
            XCTAssertTrue(refusal.reasons.first?.contains("`replace`") == true, "\(refusal)")
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: site.appendingPathComponent("public/blog-assets/tidewater").path), ["01-path-of-a-bell.svg"])
    }

    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("figure-build-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
