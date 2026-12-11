import FigureTestSupport
import XCTest
@testable import FigureCore

/// A figure is drawn into its post's folder under the next number, read back from disk, gives its description back,
/// and is never written over another unless the call says so; a folder's figures are measured again by `check`.
final class FiguresTests: XCTestCase {
    private var site: URL!

    override func setUpWithError() throws { site = try Specs.site() }
    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: site) }

    private func text(_ path: String) throws -> String { try String(contentsOf: site.appendingPathComponent(path), encoding: .utf8) }

    // MARK: Draw

    func testAFigureIsWrittenUnderTheNextNumberWithTheLineThatPlacesIt() throws {
        let first = try Figures.draw(Specs.flow, in: site)
        XCTAssertEqual(first.path, "public/blog-assets/tidewater/01-path-of-a-bell.svg")
        XCTAssertEqual(first.file, "01-path-of-a-bell.svg")
        XCTAssertEqual(first.width, 320)
        XCTAssertFalse(first.replaced)
        XCTAssertEqual(first.markdown, "![A bell is rung, heard at the harbor wall, and counted into the tide table](/blog-assets/tidewater/01-path-of-a-bell.svg \"float-right\")")
        let second = try Figures.draw(Specs.lanes, in: site)
        XCTAssertEqual(second.file, "02-two-tides.svg")
        XCTAssertEqual(second.markdown, "![Three lanes: the second tide replaces the first, is ignored, or waits beside it](/blog-assets/tidewater/02-two-tides.svg)",
                       "only a float is placed beside the text")
    }

    func testTheFileIsTheFamilysSkeletonAndWellFormed() throws {
        let drawn = try Figures.draw(Specs.flow, in: site)
        let svg = try text(drawn.path)
        XCTAssertTrue(svg.hasPrefix(#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 \#(drawn.height)" width="320" height="\#(drawn.height)" role="img" aria-label="A bell is rung"#), String(svg.prefix(200)))
        XCTAssertTrue(svg.contains("<title>The Path of a Bell</title>"))
        XCTAssertTrue(svg.contains("<desc>A bell is rung, heard at the harbor wall, and counted into the tide table</desc>"), "the alt stands in for a desc left out")
        XCTAssertTrue(svg.contains(##"<rect x="0" y="0" width="320" height="\##(drawn.height)" rx="16" fill="#FDFBF4" stroke="#E6DFD2" stroke-width="1.2"/>"##))
        XCTAssertTrue(svg.contains(##"<text class="r" x="160" y="30" font-size="15.5" fill="#14140E" text-anchor="middle" font-style="italic" opacity="0.9">The Path of a Bell</text>"##))
        XCTAssertTrue(svg.contains(".m{font-family:ui-monospace, 'SF Mono', Menlo, Consolas, monospace;white-space:pre}"))
        XCTAssertTrue(svg.contains(">HARBOR WALL</text>"), "a label is drawn in capitals")
        XCTAssertTrue(svg.contains(">bell.ring(tide)</text>"))
        XCTAssertNil(svg.range(of: #" (x|y|x1|y1|x2|y2|width|height|rx|font-size|stroke-width)="[^"]*\.\d\d"#, options: .regularExpression), "every coordinate to a tenth")
        XCTAssertNil(svg.range(of: #" d="[^"]*\.\d\d"#, options: .regularExpression), "and every point of a path")
        let lint = Process()
        lint.executableURL = URL(fileURLWithPath: "/usr/bin/xmllint")
        lint.arguments = ["--noout", site.appendingPathComponent(drawn.path).path]
        try lint.run()
        lint.waitUntilExit()
        XCTAssertEqual(lint.terminationStatus, 0)
    }

    func testWordsThatWouldBreakXMLAreEscaped() throws {
        var draft = Specs.flow
        draft.title = "Bells & <Towers>"
        draft.alt = "A \"bell\" & its tower's rope"
        draft.boxes = [FigureBox(id: "a", label: "Ring & count", code: "if a < b && c > d { }")]
        draft.arrows = nil
        let drawn = try Figures.draw(draft, in: site)
        let svg = try text(drawn.path)
        XCTAssertTrue(svg.contains(#"aria-label="A &quot;bell&quot; &amp; its tower&#x27;s rope""#))
        XCTAssertTrue(svg.contains("<title>Bells &amp; &lt;Towers&gt;</title>"))
        XCTAssertTrue(svg.contains(">if a &lt; b &amp;&amp; c &gt; d { }</text>"))
        XCTAssertEqual(try Figures.read(site.appendingPathComponent(drawn.path)), drawn.spec, "and read back as they were given")
    }

    func testEveryLayoutReadsBackSoundAndGivesItsDescriptionBack() throws {
        for (name, draft) in Specs.all {
            let drawn = try Figures.draw(draft, in: site)
            let file = try FigureFile.read(Data(contentsOf: site.appendingPathComponent(drawn.path)), named: drawn.file)
            XCTAssertEqual(file.findings(), [], name)
            XCTAssertEqual(file.spec, drawn.spec, name)
            XCTAssertEqual(file.spec, try draft.spec(), name)
            XCTAssertEqual(file.role, "img")
            XCTAssertEqual(file.title, draft.title)
            XCTAssertEqual(file.label, draft.alt)
            XCTAssertEqual(file.width, Double(drawn.width))
            XCTAssertTrue(file.colours.isSubset(of: FigurePalette.all), "\(name): \(file.colours.subtracting(FigurePalette.all))")
            // The words in the file are the words placed, each where the scene put it.
            let scene = try FigureLayouts.scene(for: drawn.spec)
            XCTAssertEqual(file.words.count, scene.texts.count, name)
            for run in file.words { XCTAssertNotNil(run.bounds, "\(name): \(run.text)") }
        }
    }

    func testADescriptionReadBackDrawsTheSameFile() throws {
        let drawn = try Figures.draw(Specs.compare, in: site)
        let before = try text(drawn.path)
        let read = try Figures.read(slug: "tidewater", name: "bell-and-lamp", in: site)
        XCTAssertEqual(read.path, drawn.path)
        let data = try JSONEncoder().encode(read.spec)
        var again = try JSONDecoder().decode(FigureDraft.self, from: data)
        again.replace = true
        let redrawn = try Figures.draw(again, in: site)
        XCTAssertTrue(redrawn.replaced)
        XCTAssertEqual(redrawn.file, drawn.file, "it keeps its number")
        XCTAssertEqual(try text(redrawn.path), before)
    }

    // MARK: Names and numbers

    func testATakenNameIsRefusedUnlessTheCallSaysReplace() throws {
        _ = try Figures.draw(Specs.flow, in: site)
        let before = try text("public/blog-assets/tidewater/01-path-of-a-bell.svg")
        var changed = Specs.flow
        changed.title = "Another Bell"
        assertRefused(.input, saying: "01-path-of-a-bell.svg is already there: give `replace` as true") { _ = try Figures.draw(changed, in: self.site) }
        XCTAssertEqual(try text("public/blog-assets/tidewater/01-path-of-a-bell.svg"), before, "nothing was written")
        changed.replace = true
        let again = try Figures.draw(changed, in: site)
        XCTAssertEqual(again.file, "01-path-of-a-bell.svg")
        XCTAssertTrue(try text(again.path).contains("<title>Another Bell</title>"))
    }

    func testANameIsMadeKebabAndMayCarryItsNumber() throws {
        var draft = Specs.flow
        draft.name = "Path of a Bell!"
        XCTAssertEqual(try Figures.draw(draft, in: site).file, "01-path-of-a-bell.svg")
        draft.name = "07-the-lamp.svg"
        XCTAssertEqual(try Figures.draw(draft, in: site).file, "07-the-lamp.svg")
        draft.name = "after the lamp"
        XCTAssertEqual(try Figures.draw(draft, in: site).file, "08-after-the-lamp.svg", "the next number is one past the highest")
        draft.name = "07-another"
        assertRefused(.input, saying: "The number 07 is 07-the-lamp.svg's: leave the number off `name` and the figure takes the next, 09.") { _ = try Figures.draw(draft, in: self.site) }
        draft.name = "07"
        assertRefused(.input, saying: "name the figure in a few words") { _ = try Figures.draw(draft, in: self.site) }
    }

    func testItWritesOnlyInASitesFolderUnderAPostsSlug() throws {
        var draft = Specs.flow
        draft.slug = "Tide Water"
        assertRefused(.input, saying: "a post's slug is lower-case letters, digits and hyphens") { _ = try Figures.draw(draft, in: self.site) }
        draft.slug = "../outside"
        assertRefused(.input, saying: "a post's slug is") { _ = try Figures.draw(draft, in: self.site) }
        let bare = FileManager.default.temporaryDirectory.appendingPathComponent("figure-bare-\(UUID().uuidString.prefix(6))", isDirectory: true)
        try FileManager.default.createDirectory(at: bare, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bare) }
        assertRefused(.input, saying: "There is no public/ folder") { _ = try Figures.draw(Specs.flow, in: bare) }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: bare.path), [], "and makes none")
    }

    // MARK: Refusals, each naming its fix, each before anything is written

    func testWhatIsMissingIsSaidOnce() {
        assertRefused(.input, saying: "A figure needs `slug` (the post's slug), `name` (the file's name, like path-of-a-send), `layout` (flow, compare, code, lanes), `title`, `alt` (what the figure shows, in a sentence), `boxes`: give them and draw again.") {
            _ = try Figures.draw(FigureDraft(), in: self.site)
        }
    }

    func testWordsThatDoNotFitAreRefusedWithHowManyDo() throws {
        var draft = Specs.flow
        draft.title = "The Path of a Bell From the Keeper's Hand to the Harbor Wall and On to the Tide Table"
        assertRefused(.input, saying: "`title` (", "characters and about", "fit at `float`: shorten it to about", "or use a wider `width`") { _ = try Figures.draw(draft, in: self.site) }
        draft = Specs.flow
        draft.boxes?[2].note = "the keeper who climbs the tower every night at dusk and again at dawn"
        assertRefused(.input, saying: "The note of box `before` (", "shorten it to about", "give the box a row of its own") { _ = try Figures.draw(draft, in: self.site) }
        draft.width = .wide
        XCTAssertNoThrow(try Figures.draw(draft, in: site), "a wider figure holds it")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: site.appendingPathComponent("public/blog-assets/tidewater").path).count, 1, "the refused ones wrote nothing")
    }

    /// A refusal's "about N fit" is a length that draws: the model that shortens to it is not refused a second time.
    func testTheLengthARefusalNamesIsOneThatDraws() throws {
        let long = "the keeper who climbs the tower every night at dusk and again at dawn and then once more at noon to wind the clock that the whole town sets its own by"
        let cases: [(String, (inout FigureDraft, String) -> Void)] = [
            ("label", { $0.boxes?[1].label = $1 }), ("note", { $0.boxes?[2].note = $1 }), ("title", { $0.title = $1 }),
            ("subtitle", { $0.subtitle = $1 }), ("footer", { $0.footer = $1 }),
        ]
        for width in FigureWidth.allCases {
            for (name, set) in cases {
                var draft = Specs.flow
                draft.width = width
                draft.name = "\(name)-\(width.rawValue)"
                set(&draft, long)
                let reason: String
                do {
                    _ = try Figures.draw(draft, in: site)
                    continue // a wide figure holds some of them whole
                } catch let error as FigureError {
                    reason = error.reason
                }
                let said = try XCTUnwrap(reason.firstMatch(of: /about (\d+) fit/)?.1, "\(name) at \(width.rawValue): \(reason)")
                let count = try XCTUnwrap(Int(said))
                XCTAssertLessThan(count, long.count, reason)
                XCTAssertGreaterThan(count, 10, reason)
                set(&draft, String(long.prefix(count)).trimmingCharacters(in: .whitespaces))
                XCTAssertNoThrow(try Figures.draw(draft, in: site), "\(name) at \(width.rawValue), cut to the \(count) characters it was told fit")
            }
        }
    }

    func testAnArrowMustNameBoxesThatAreThere() {
        var draft = Specs.flow
        draft.arrows = [FigureArrow(from: "ring", to: "harbour")]
        assertRefused(.input, saying: "An arrow names `harbour`, and no box has that id: the boxes are `ring`, `wall`, `before`, `count`, `after`, `table`.") {
            _ = try Figures.draw(draft, in: self.site)
        }
        draft.arrows = [FigureArrow(from: "ring")]
        assertRefused(.input, saying: "An arrow in `flow` runs `from` one box `to` another") { _ = try Figures.draw(draft, in: self.site) }
        draft.arrows = [FigureArrow(from: "ring", to: "ring")]
        assertRefused(.input, saying: "to itself") { _ = try Figures.draw(draft, in: self.site) }
        draft.arrows = [FigureArrow(from: "Harbor wall", to: "COUNT")]
        XCTAssertNoThrow(try Figures.draw(draft, in: site), "a box is found by its label too")
    }

    func testArrowsThatCrossAreRefusedWithTheBoxesToSwap() {
        var draft = Specs.flow
        draft.boxes = [FigureBox(id: "a", label: "Bell", row: 1), FigureBox(id: "b", label: "Lamp", row: 1), FigureBox(id: "c", label: "Town", row: 2), FigureBox(id: "d", label: "Ships", row: 2)]
        draft.arrows = [FigureArrow(from: "a", to: "d"), FigureArrow(from: "b", to: "c")]
        assertRefused(.input, saying: "The arrows from `a` to `d` and from `b` to `c` cross: put `c` before `d` in its row, or `b` before `a`, or leave one of them out.") {
            _ = try Figures.draw(draft, in: self.site)
        }
    }

    func testARowHoldsOnlySoManyBoxes() {
        var draft = Specs.flow
        draft.boxes = (1...4).map { FigureBox(label: "Bell \($0)", row: 1) }
        draft.arrows = nil
        assertRefused(.input, saying: "Row 1 holds 4 boxes and `float` holds 3 side by side: move some to another row, or use a wider `width`.") {
            _ = try Figures.draw(draft, in: self.site)
        }
        draft.width = .medium
        XCTAssertNoThrow(try Figures.draw(draft, in: site))
    }

    func testCompareNeedsItsGroups() {
        var draft = Specs.compare
        draft.boxes?[3].group = nil
        assertRefused(.input, saying: "In `compare` every box names its column in `group`, and box `spark` has none") { _ = try Figures.draw(draft, in: self.site) }
        draft = Specs.compare
        for index in draft.boxes!.indices { draft.boxes![index].group = "Bell" }
        draft.arrows = nil
        assertRefused(.input, saying: "give the boxes two or more `group`s, or use `flow`") { _ = try Figures.draw(draft, in: self.site) }
    }

    func testACodeLineIsNeverBrokenSoALongOneIsRefusedWithWhatALineHolds() {
        var draft = Specs.code
        draft.boxes?[0].lines?[1] = "bell.rope = Rope(length: 9, fibre: .hemp, keeper: harbor.keeper)"
        assertRefused(.input, saying: "Line 2 of panel `hand` is 64 characters and a line there holds", "at `float`: shorten it and end it with …, show fewer panels or use a wider `width`.") {
            _ = try Figures.draw(draft, in: self.site)
        }
        draft = Specs.code
        draft.arrows = [FigureArrow(from: "hand", to: "said")]
        assertRefused(.input, saying: "`code` draws panels of code and no arrows") { _ = try Figures.draw(draft, in: self.site) }
        draft = Specs.code
        draft.boxes?[1].lines = nil
        assertRefused(.input, saying: "box `said` has none: give it the lines of code to show") { _ = try Figures.draw(draft, in: self.site) }
    }

    func testABarTooShortForItsLabelIsRefusedWithTheEndThatHoldsIt() {
        var draft = Specs.lanes
        draft.boxes?[1].bars?[1] = FigureBar(label: "B, ignored by the keeper", start: 40, end: 46, tone: .quiet)
        assertRefused(.input, saying: "The bar \"B, ignored by the keeper\" of lane `b2` is 6 long and its label needs", "give it an `end` of", "or shorten the label to about") {
            _ = try Figures.draw(draft, in: self.site)
        }
        draft = Specs.lanes
        draft.boxes?[0].bars?[0] = FigureBar(label: "tide A", start: 60, end: 40)
        assertRefused(.input, saying: "runs from 60 to 40: `start` comes before `end`") { _ = try Figures.draw(draft, in: self.site) }
        draft = Specs.lanes
        draft.arrows = [FigureArrow(from: "b1", to: "b2")]
        assertRefused(.input, saying: "In `lanes` an arrow is a moment across every lane: give it `at`") { _ = try Figures.draw(draft, in: self.site) }
    }

    // MARK: Read and check

    func testAFigureDrawnByHandCarriesNoDescription() throws {
        let folder = site.appendingPathComponent("public/blog-assets/tidewater", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Specs.byHand().write(to: folder.appendingPathComponent("01-a-bell.svg"), atomically: true, encoding: .utf8)
        assertRefused(.input, saying: "01-a-bell.svg was drawn by hand, so it carries no description to read") {
            _ = try Figures.read(slug: "tidewater", name: "a-bell", in: self.site)
        }
        assertRefused(.input, saying: "No figure called the-lamp is in public/blog-assets/tidewater: it holds `01-a-bell.svg`.") {
            _ = try Figures.read(slug: "tidewater", name: "the-lamp", in: self.site)
        }
        assertRefused(.input, saying: "There is no public/blog-assets/saltmere") { _ = try Figures.read(slug: "saltmere", name: "a-bell", in: self.site) }
    }

    func testCheckMeasuresEveryFigureOfAFolderAgain() throws {
        _ = try Figures.draw(Specs.flow, in: site)
        let folder = site.appendingPathComponent("public/blog-assets/tidewater", isDirectory: true)
        try Specs.byHand().write(to: folder.appendingPathComponent("02-a-bell.svg"), atomically: true, encoding: .utf8)
        let wide = ##"<text class="s" x="300" y="80" font-size="9" fill="#FF00FF" text-anchor="start">the keeper climbs the tower</text>"##
        try Specs.byHand(extra: wide).write(to: folder.appendingPathComponent("03-too-wide.svg"), atomically: true, encoding: .utf8)
        try "<svg xmlns=\"http://www.w3.org/2000/svg\"><text>open".write(to: folder.appendingPathComponent("04-broken.svg"), atomically: true, encoding: .utf8)
        try "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"320\" height=\"100\" viewBox=\"0 0 320 90\"/>".write(to: folder.appendingPathComponent("05-bare.svg"), atomically: true, encoding: .utf8)
        // An older figure: a viewBox and a title, a font on its root. It is a picture with a name and a size; its words are not measured.
        try "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 880 370\" role=\"img\" font-family=\"system-ui\"><title>A timeline</title><rect width=\"880\" height=\"370\" fill=\"#2A78D6\"/><text x=\"870\" y=\"20\" font-size=\"14\">the keeper climbs</text></svg>"
            .write(to: folder.appendingPathComponent("06-older.svg"), atomically: true, encoding: .utf8)
        // A figure that figure drew, edited by hand since: held to the palette.
        let edited = try text("public/blog-assets/tidewater/01-path-of-a-bell.svg").replacingOccurrences(of: "stroke=\"#46965A\"", with: "stroke=\"#00FF00\"")
        try edited.write(to: folder.appendingPathComponent("07-edited.svg"), atomically: true, encoding: .utf8)

        let reports = try Figures.check(slug: "tidewater", in: site)
        XCTAssertEqual(reports.map(\.file), (["01-path-of-a-bell", "02-a-bell", "03-too-wide", "04-broken", "05-bare", "06-older", "07-edited"]).map { "public/blog-assets/tidewater/\($0).svg" })
        XCTAssertEqual(reports.map(\.drawn), ["figure", "hand", "hand", "hand", "hand", "hand", "figure"])
        XCTAssertEqual(reports[0].findings, [])
        XCTAssertEqual(reports[1].findings, [])
        XCTAssertEqual([reports[1].width, reports[1].height], [320, 120])
        XCTAssertEqual(reports[2].findings.count, 1, "\(reports[2].findings)")
        XCTAssertTrue(reports[2].findings[0].hasPrefix("\"the keeper climbs the tower\" runs "), reports[2].findings[0])
        XCTAssertTrue(reports[2].findings[0].hasSuffix(" px outside the picture"), reports[2].findings[0])
        XCTAssertTrue(reports[3].findings.first?.contains("04-broken.svg is not well-formed XML at line 1") == true, "\(reports[3].findings)")
        XCTAssertEqual(reports[4].findings, ["its root has no role=\"img\", so a screen reader does not read it as one picture",
                                             "it has no aria-label and no <title>: say what it shows", "its viewBox (320×90) is not its size (320×100)"])
        XCTAssertEqual(reports[5].findings, [], "a hand-drawn picture keeps its own colours and its own fonts")
        XCTAssertEqual([reports[5].width, reports[5].height], [880, 370])
        XCTAssertEqual(reports[6].findings, ["it uses #00FF00, outside the figures' colours: a page in the dark inverts every colour, so keep to the palette"])
        XCTAssertEqual(try Figures.check(slug: nil, in: site), reports, "with no slug, every post's")
    }

    private func assertRefused(_ kind: FigureError.Kind, saying: String..., line: UInt = #line, _ body: () throws -> Void) {
        do {
            try body()
            XCTFail("it was not refused", line: line)
        } catch let error as FigureError {
            XCTAssertEqual(error.kind, kind, line: line)
            for part in saying { XCTAssertTrue(error.reason.contains(part), "\(error.reason)\n  does not say: \(part)", line: line) }
        } catch {
            XCTFail("a fault, not a refusal: \(error)", line: line)
        }
    }
}
