/// What a figure run says as it goes: its answer. Progress reaches the host as notes (`host.note`).
public enum FigureFrame: Sendable {
    case answered(FigureResult)

    public var result: FigureResult? {
        if case .answered(let result) = self { return result }
        return nil
    }
}
