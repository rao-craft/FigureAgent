//  WHAT: A description placed by its layout, and held: the one way a figure goes from words to marks.
//  PIN:  SOUND OR REFUSED. Whatever a layout placed is checked (`FigureScene.problems`) before it is given back; a
//        layout's own refusals name the box and the fix, and this one is the net under them.

import Foundation

public enum FigureLayouts {
    /// How many boxes a figure holds.
    static let most = 16

    /// The figure placed, every mark with its coordinates.
    public static func scene(for spec: FigureSpec) throws -> FigureScene {
        guard !spec.boxes.isEmpty else { throw FigureError.input("A figure needs `boxes`: give at least one.") }
        guard spec.boxes.count <= most else {
            throw FigureError.input("There are \(spec.boxes.count) boxes and a figure holds \(most): a figure that says less is read; split it in two.")
        }
        let scene: FigureScene
        switch spec.layout {
        case .flow: scene = try FlowLayout.scene(spec)
        case .compare: scene = try CompareLayout.scene(spec)
        case .code: scene = try CodeLayout.scene(spec)
        case .lanes: scene = try LanesLayout.scene(spec)
        }
        let problems = scene.problems()
        guard problems.isEmpty else {
            let said = problems.prefix(3).joined(separator: "; ")
            throw FigureError.input("The figure cannot be placed as described (\(said)): use fewer or shorter words, fewer boxes in a row\(spec.width == .wide ? "" : ", or a wider `width`").")
        }
        return scene
    }
}
