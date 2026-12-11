import FigureTestSupport
import XCTest
@testable import FigureCore

/// Each layout places a description soundly: nothing over anything else, nothing outside the card, every join ending
/// on the edge of the box it points at; and the same description is the same figure.
final class FigureLayoutTests: XCTestCase {
    private func scene(_ draft: FigureDraft) throws -> FigureScene { try FigureLayouts.scene(for: try draft.spec()) }

    func testEveryLayoutAtEveryWidthIsSound() throws {
        for (name, base) in Specs.all {
            for width in FigureWidth.allCases {
                var draft = base
                draft.width = width
                // A float holds two panels and three in a row; every sample here is within that.
                let scene = try scene(draft)
                XCTAssertEqual(scene.problems(), [], "\(name) at \(width)")
                XCTAssertEqual(scene.width, width.pixels)
                XCTAssertGreaterThan(scene.height, 100, "\(name) at \(width)")
                XCTAssertEqual(scene.height, scene.height.rounded(), "a whole number of pixels")
            }
        }
    }

    func testTheSameDescriptionIsTheSameFile() throws {
        for (name, draft) in Specs.all {
            let spec = try draft.spec()
            XCTAssertEqual(FigureSVG.svg(try FigureLayouts.scene(for: spec), spec: spec), FigureSVG.svg(try FigureLayouts.scene(for: spec), spec: spec), name)
        }
    }

    // MARK: flow

    func testFlowStacksItsRowsAndSetsARowsBoxesSideBySide() throws {
        let scene = try scene(Specs.flow)
        let rect = { (id: String) in try XCTUnwrap(scene.box(id)).rect }
        XCTAssertLessThan(try rect("ring").maxY, try rect("wall").minY)
        XCTAssertLessThan(try rect("wall").maxY, try rect("count").minY)
        XCTAssertLessThan(try rect("count").maxY, try rect("table").minY)
        XCTAssertEqual(try rect("before").minY, try rect("count").minY)
        XCTAssertEqual(try rect("after").height, try rect("count").height)
        XCTAssertLessThan(try rect("before").maxX, try rect("count").minX)
        XCTAssertLessThan(try rect("count").maxX, try rect("after").minX)
        XCTAssertEqual(try rect("count").midX, 160, accuracy: 0.6, "the middle of three stands on the card's middle")
        XCTAssertEqual(try rect("wall").midX, 160, accuracy: 0.6)
    }

    func testEveryArrowEndsOnTheEdgeOfTheBoxItPointsAt() throws {
        for draft in [Specs.flow, Specs.compare] {
            let spec = try draft.spec()
            let scene = try FigureLayouts.scene(for: spec)
            let heads = scene.strokes.filter { $0.fill != nil }
            let arrows = (spec.arrows ?? []).filter { ($0.kind ?? .arrow) != .same && ($0.kind ?? .arrow) != .line }
            XCTAssertEqual(heads.count, arrows.count)
            for (head, arrow) in zip(heads, arrows) {
                let target = try XCTUnwrap(scene.box(try XCTUnwrap(arrow.to))).rect
                let tip = head.points[0]
                let onEdge = (abs(tip.y - target.minY) < 0.01 || abs(tip.y - target.maxY) < 0.01) && tip.x > target.minX && tip.x < target.maxX
                    || (abs(tip.x - target.minX) < 0.01 || abs(tip.x - target.maxX) < 0.01) && tip.y > target.minY && tip.y < target.maxY
                XCTAssertTrue(onEdge, "\(arrow.from ?? "")→\(arrow.to ?? ""): \(tip) on \(target)")
            }
        }
    }

    func testFlowWithNoArrowsPointsEachBoxAtTheNext() throws {
        var draft = Specs.flow
        draft.boxes = [FigureBox(label: "Pull"), FigureBox(label: "Ring"), FigureBox(label: "Heard")]
        draft.arrows = nil
        let scene = try scene(draft)
        XCTAssertEqual(scene.boxes.map(\.id), ["b1", "b2", "b3"], "boxes with no id are b1, b2, …")
        XCTAssertEqual(scene.strokes.filter { $0.fill != nil }.count, 2)
        draft.arrows = []
        XCTAssertEqual(try self.scene(draft).strokes.count, 0, "an empty list is no arrows")
    }

    func testALabelStandsBesideItsArrowAndTouchesNothing() throws {
        let scene = try scene(Specs.flow)
        let label = try XCTUnwrap(scene.texts.first { $0.text == "always" })
        XCTAssertEqual(label.fill, FigurePalette.gold)
        let count = try XCTUnwrap(scene.box("count")).rect, table = try XCTUnwrap(scene.box("table")).rect
        XCTAssertGreaterThan(label.bounds.minY, count.maxY)
        XCTAssertLessThan(label.bounds.maxY, table.minY)
    }

    func testAnArrowABoxIsInTheWayOfGoesRoundAlongTheSide() throws {
        var draft = Specs.flow
        draft.boxes = [FigureBox(id: "top", label: "Tower"), FigureBox(id: "mid", label: "Stair"), FigureBox(id: "low", label: "Door")]
        draft.arrows = [FigureArrow(from: "top", to: "mid"), FigureArrow(from: "mid", to: "low"), FigureArrow(from: "low", to: "top", label: "again", kind: .dashed)]
        let scene = try scene(draft)
        XCTAssertEqual(scene.problems(), [])
        let round = try XCTUnwrap(scene.strokes.first { $0.path?.contains("Q") == true })
        let stair = try XCTUnwrap(scene.box("mid")).rect
        XCTAssertGreaterThan(try XCTUnwrap(round.points.map(\.x).max()), stair.maxX, "it runs outside the boxes")
        XCTAssertEqual(round.stroke, FigurePalette.gold)
        XCTAssertNotNil(scene.texts.first { $0.text == "again" })
    }

    func testAPairThatRunsBothWaysStandsApart() throws {
        var draft = Specs.flow
        draft.boxes = [FigureBox(id: "a", label: "Bell", row: 1), FigureBox(id: "b", label: "Lamp", row: 1)]
        draft.arrows = [FigureArrow(from: "a", to: "b"), FigureArrow(from: "b", to: "a", kind: .dashed)]
        let lines = try scene(draft).strokes.compactMap(\.line)
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(abs(lines[0].from.y - lines[1].from.y), 10, accuracy: 0.01)
    }

    // MARK: compare

    func testCompareSetsOneColumnPerGroupWithItsBoxesLevel() throws {
        let scene = try scene(Specs.compare)
        let rect = { (id: String) in try XCTUnwrap(scene.box(id)).rect }
        XCTAssertEqual(try rect("pull").minX, try rect("ring").minX)
        XCTAssertEqual(try rect("pull").minX, try rect("heard").minX)
        XCTAssertEqual(try rect("pull").minY, try rect("spark").minY)
        XCTAssertEqual(try rect("ring").minY, try rect("burn").minY)
        XCTAssertEqual(try rect("pull").width, try rect("spark").width)
        XCTAssertLessThan(try rect("pull").maxX, try rect("spark").minX)
        let headings = scene.texts.filter { $0.what.hasPrefix("the heading") }
        XCTAssertEqual(headings.map(\.text), ["BELL", "LAMP"])
        XCTAssertEqual(try XCTUnwrap(headings.first).x, try rect("pull").midX, accuracy: 0.01)
        XCTAssertEqual(scene.texts.filter { $0.text == "≈" }.count, 2)
    }

    func testCompareDrawsOnlyTheArrowsItIsGiven() throws {
        var draft = Specs.compare
        draft.arrows = nil
        XCTAssertEqual(try scene(draft).strokes.count, 0)
    }

    // MARK: code

    func testCodeSetsPanelsOfOneHeightAndNeverBreaksALine() throws {
        let spec = try Specs.code.spec()
        let scene = try FigureLayouts.scene(for: spec)
        XCTAssertEqual(scene.boxes.map(\.id), ["hand", "said"])
        XCTAssertEqual(scene.boxes[0].rect.height, scene.boxes[1].rect.height)
        XCTAssertEqual(scene.boxes[0].rect.minY, scene.boxes[1].rect.minY)
        let lines = scene.texts.filter { $0.style.face == .mono }
        XCTAssertEqual(lines.map(\.text), spec.boxes.flatMap { $0.lines ?? [] }, "each line as written, indentation kept")
        XCTAssertEqual(try XCTUnwrap(lines.first { $0.text.hasPrefix("//") }).fill, FigurePalette.muted, "a comment is grey")
        XCTAssertEqual(scene.boxes[1].stroke, FigurePalette.gold)
        XCTAssertNotNil(scene.texts.first { $0.text == "bells within towers" && $0.fill == FigurePalette.gold })
    }

    // MARK: lanes

    func testLanesDrawEachBarFromItsStartToItsEnd() throws {
        let scene = try scene(Specs.lanes)
        let a = try XCTUnwrap(scene.box("b1-1")).rect, b = try XCTUnwrap(scene.box("b1-2")).rect
        XCTAssertEqual(a.maxX, b.minX, accuracy: 0.01, "one ends at 40 where the other starts")
        XCTAssertEqual(a.minY, b.minY, "bars that do not overlap share a line")
        XCTAssertEqual(b.width / a.width, 55.0 / 40.0, accuracy: 0.001)
        let over = try XCTUnwrap(scene.box("b2-1")).rect, under = try XCTUnwrap(scene.box("b2-2")).rect
        XCTAssertGreaterThan(under.minY, over.maxY, "bars that overlap in time stand one under the other")
        let moment = try XCTUnwrap(scene.strokes.first { $0.what == "the moment at 40" })
        XCTAssertEqual(try XCTUnwrap(moment.line).from.x, b.minX, accuracy: 0.01)
        XCTAssertNotNil(scene.texts.first { $0.text == "second tide" })
        XCTAssertEqual(scene.texts.filter { $0.style.face == .mono }.map(\.text), [".replace", ".ignore", ".beside"])
    }

    // MARK: the head and the foot

    func testTheSkeletonIsTheFamilys() throws {
        let scene = try scene(Specs.flow)
        let title = try XCTUnwrap(scene.texts.first { $0.what == "the title" })
        XCTAssertEqual([title.x, title.y, title.style.size], [160, 30, 15.5])
        XCTAssertEqual(title.style, FigureStyle(.serif, 15.5, italic: true))
        let subtitle = try XCTUnwrap(scene.texts.first { $0.what == "the subtitle" })
        XCTAssertEqual([subtitle.y, subtitle.style.size], [47, 9.4])
        let footer = try XCTUnwrap(scene.texts.first { $0.what == "the footer" })
        XCTAssertEqual(footer.style, FigureStyle(.serif, 12, italic: true))
        XCTAssertEqual(scene.height, footer.y + 14)
        XCTAssertEqual(try XCTUnwrap(scene.box("ring")).rect.minY, 62, "the marks start at 62 under a subtitle")
        var bare = Specs.flow
        bare.subtitle = nil
        XCTAssertEqual(try XCTUnwrap(try self.scene(bare).box("ring")).rect.minY, 50, "and at 50 with none")
    }

    func testAFooterBreaksWhereItIsToldToAndOnItsOwnWhenItMust() throws {
        let scene = try scene(Specs.code)
        XCTAssertEqual(scene.texts.filter { $0.what.contains("of the footer") }.map(\.text), ["built by hand —", "or said once"])
        var long = Specs.flow
        long.footer = "if we know which bell was rung we can always say what the count will be"
        let lines = try self.scene(long).texts.filter { $0.what.contains("of the footer") }
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines.map(\.text).joined(separator: " "), long.footer)
    }
}
