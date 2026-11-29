public import CarrierCore

/// Plays many breaches with one stopping rule and counts where they ended.
/// Run `i` uses `Seed.derive(seed, "breach/i")`.
public struct BreachSimulation: Sendable {
    public let engine: BreachEngine
    public let roleID: String
    public let policy: BreachBot.Policy
    /// Owned neighbours for every breach, instead of the role's roll.
    public let owned: Int?

    public init(content: BreachContent, roleID: String, policy: BreachBot.Policy, owned: Int? = nil) {
        engine = BreachEngine(content: content)
        self.roleID = roleID
        self.policy = policy
        self.owned = owned
    }

    public func run(runs: Int, seed: UInt64) -> BreachReport {
        var report = BreachReport(runs: runs, depths: engine.content.maxDepth)
        let bot = BreachBot(engine: engine, policy: policy)
        for index in 0..<max(0, runs) {
            var (state, _) = engine.start(seed: Seed.derive(seed, "breach/\(index)"), roleID: roleID, owned: owned)
            var steps = 0
            while !state.isOver && steps < 500 {
                state = engine.apply(bot.next(state), to: state).0
                steps += 1
            }
            report.add(state, prizeDepth: engine.prize(of: state)?.depth ?? 0)
        }
        return report
    }
}

/// Where a batch of breaches ended.
public struct BreachReport: Sendable, Equatable {
    public let runs: Int
    /// `kept[d]`: breaches that ended with the prize for depth `d` (0: none).
    public var kept: [Int]
    public var traced = 0
    public var turns = 0

    init(runs: Int, depths: Int) {
        self.runs = runs
        kept = Array(repeating: 0, count: depths + 1)
    }

    mutating func add(_ state: BreachState, prizeDepth: Int) {
        if kept.indices.contains(prizeDepth) { kept[prizeDepth] += 1 }
        if state.outcome == .traced { traced += 1 }
        turns += state.turn
    }

    public func percent(_ count: Int) -> Int {
        runs > 0 ? count * 100 / runs : 0
    }
}
