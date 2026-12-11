import XCTest
@testable import FigureCore

/// Words are measured with the fonts a browser sets them in, never guessed from a count; and made to fit by size,
/// then by lines, then not at all.
final class FigureMeasureTests: XCTestCase {
    func testEveryFaceIsMeasuredWithAFontThisMacHas() {
        for face in FigureFace.allCases {
            XCTAssertFalse(FigureMeasure.families(face).isEmpty, "\(face)")
            XCTAssertGreaterThan(FigureMeasure.width("Harbor", FigureStyle(face, 9)), 10, "\(face)")
        }
    }

    func testWidthFollowsTheWordsTheSizeTheWeightAndTheSpacing() {
        let plain = FigureStyle(.sans, 9)
        XCTAssertEqual(FigureMeasure.width("", plain), 0)
        XCTAssertGreaterThan(FigureMeasure.width("Harbor wall", plain), FigureMeasure.width("Harbor", plain))
        XCTAssertGreaterThan(FigureMeasure.width("Harbor", FigureStyle(.sans, 12)), FigureMeasure.width("Harbor", plain))
        XCTAssertGreaterThan(FigureMeasure.width("Harbor", FigureStyle(.sans, 9, bold: true)), FigureMeasure.width("Harbor", plain))
        XCTAssertEqual(FigureMeasure.width("Harbor", FigureStyle(.sans, 9, spacing: 0.1)), FigureMeasure.width("Harbor", plain) + 0.1 * 9 * 6, accuracy: 0.001)
    }

    func testMonospaceGivesEveryCharacterTheSameRoomSpacesIncluded() {
        let mono = FigureStyle(.mono, 7)
        XCTAssertEqual(FigureMeasure.width("iiii", mono), FigureMeasure.width("WWWW", mono), accuracy: 0.01)
        XCTAssertEqual(FigureMeasure.width("  if", mono), FigureMeasure.width("elif", mono), accuracy: 0.01, "indentation is drawn")
    }

    func testWordsThatFitAreLeftAtTheirSize() {
        let style = FigureStyle(.sans, 9)
        XCTAssertEqual(FigureFit.fit("Harbor", style, width: 200, floor: 7), FigureFit(size: 9, lines: ["Harbor"]))
    }

    func testWordsAreMadeSmallerBeforeTheyAreBroken() throws {
        let style = FigureStyle(.sans, 9)
        let full = FigureMeasure.width("the harbor wall at dusk", style)
        let fitted = try XCTUnwrap(FigureFit.fit("the harbor wall at dusk", style, width: full * 0.9, floor: 7, lines: 2))
        XCTAssertEqual(fitted.lines, ["the harbor wall at dusk"])
        XCTAssertLessThan(fitted.size, 9)
        XCTAssertGreaterThanOrEqual(fitted.size, 7)
    }

    func testWordsTooLongForOneLineAreBrokenEvenly() throws {
        let style = FigureStyle(.sans, 9)
        let full = FigureMeasure.width("the harbor wall at dusk", style)
        let fitted = try XCTUnwrap(FigureFit.fit("the harbor wall at dusk", style, width: full * 0.6, floor: 8.4, lines: 2))
        XCTAssertEqual(fitted.lines.count, 2)
        XCTAssertEqual(fitted.lines.joined(separator: " "), "the harbor wall at dusk")
        XCTAssertEqual(fitted.size, 9, "two lines at the full size, before two smaller ones")
        for line in fitted.lines { XCTAssertLessThanOrEqual(FigureMeasure.width(line, style), full * 0.6) }
    }

    func testWordsThatFitNoWayAreNotFitted() {
        XCTAssertNil(FigureFit.fit("the harbor wall at dusk and again at dawn", FigureStyle(.sans, 9), width: 40, floor: 7, lines: 2))
        XCTAssertNil(FigureFit.fit("antidisestablishmentarianism", FigureStyle(.sans, 9), width: 40, floor: 7, lines: 2), "one word has no place to break")
    }

    func testNumbersAreWrittenToATenth() {
        XCTAssertEqual(FigureSVG.number(160), "160")
        XCTAssertEqual(FigureSVG.number(86.04), "86")
        XCTAssertEqual(FigureSVG.number(86.25), "86.3")
        XCTAssertEqual(FigureSVG.number(7.4), "7.4")
    }

    func testTextIsEscapedForXML() {
        XCTAssertEqual(FigureSVG.escaped(#"a < b && "c" > 'd'"#), "a &lt; b &amp;&amp; &quot;c&quot; &gt; &#x27;d&#x27;")
    }
}
