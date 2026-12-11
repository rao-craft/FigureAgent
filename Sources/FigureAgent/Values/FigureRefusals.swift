import FigureCore
import GraniteAgents

/// The core's refusals as the answer standard counts them: a description to correct (`input`: words that do not fit, a
/// join that cannot be drawn, a name that is taken), and this Mac failing to write or read back a file (`device`).
extension FigureError: AgentRefusing {
    public var refusal: AgentRefusal {
        switch kind {
        case .input: return AgentRefusal(.input, reason)
        case .device: return AgentRefusal(.device, reason)
        }
    }
}
