import GraniteAgents

/// Figure's place in Granite's roster: an app that links this package finds the `figure` agent with
/// `GraniteRoster.discovered()`, with nothing listed by hand.
@used @section("__DATA_CONST,__granite")
let figureRecord: GraniteRoster.Record = { GraniteRoster.record(FigureAgent.self) }
