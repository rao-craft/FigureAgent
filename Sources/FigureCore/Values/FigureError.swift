/// Why a figure was not drawn, read or checked: a kind, and a sentence that says the fix.
public struct FigureError: Error, Equatable, Sendable, CustomStringConvertible {
    public enum Kind: String, Sendable {
        /// The description: a field missing, words that do not fit, a join the layout cannot draw, a name already taken.
        case input
        /// This Mac could not do the work: a folder that cannot be written, a file that reads back wrong.
        case device
    }

    public let kind: Kind
    /// One sentence, its fix in it.
    public let reason: String

    public init(_ kind: Kind, _ reason: String) {
        self.kind = kind
        self.reason = reason
    }

    public static func input(_ reason: String) -> FigureError { FigureError(.input, reason) }
    public static func device(_ reason: String) -> FigureError { FigureError(.device, reason) }

    public var description: String { reason }
}
