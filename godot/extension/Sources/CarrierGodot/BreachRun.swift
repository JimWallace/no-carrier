import CarrierCore

/// A run of breaches as the Godot screen plays it (`breach.json`, `run`):
/// the servers in order from the starter deck, a program picked after each
/// breach that was not traced, and a new run after a trace or the last
/// server. It holds no rule; each breach is the engine's.
struct BreachRun {
    /// The deck the next breach starts with.
    private(set) var deck: [String]
    /// Which server of the run is next, from 0.
    private(set) var rung = 0
    /// `--role`: every breach is this role instead of the run's ladder.
    let fixedRole: String?

    /// The deck the run starts and restarts with.
    let startDeck: [String]

    init(content: BreachContent, fixedRole: String?, deck: [String]? = nil) {
        startDeck = deck ?? content.starterDeck
        self.deck = startDeck
        self.fixedRole = fixedRole
    }

    /// The role of the breach at this point of the run.
    func role(_ content: BreachContent) -> String {
        fixedRole ?? content.run.servers[min(rung, content.run.servers.count - 1)]
    }

    /// Whether a breach that ended in `outcome` ends the run: a trace, or
    /// the last server of the ladder.
    func endsRun(_ outcome: BreachOutcome?, content: BreachContent) -> Bool {
        if case .traced = outcome { return true }
        if case .timeUp = outcome { return true }
        return fixedRole == nil && rung + 1 >= content.run.servers.count
    }

    /// On to the next server, with `program` added to the deck.
    mutating func advance(adding program: String?) {
        if let program { deck.append(program) }
        rung += 1
    }

    /// Back to the starter deck and the first server.
    mutating func restart(_ content: BreachContent) {
        deck = startDeck
        rung = 0
    }
}
