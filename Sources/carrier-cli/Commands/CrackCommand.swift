import ArgumentParser
import CarrierCore
import CarrierSim

/// `carrier crack --sim N`: bots play the code-cracking prototype
/// (addendum 03) and report, for tuning. The crack is played in Godot.
struct CrackCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "crack",
        abstract: "Simulate cracks with a bot (--sim N), or value the reward cards. Play it in Godot."
    )

    @OptionGroup var seedOption: SeedOption
    @OptionGroup var contentOptions: ContentOptions

    @Option(name: .long, help: "Play this many cracks with a bot instead, and report how they went.")
    var sim: Int?

    @Option(
        name: .long,
        help: "One server, by id (see crack.json), instead of the run. With --sim and none: every server.")
    var server: String?

    @Option(name: .long, help: "With --sim: add this card to the starter deck. Repeat for more.")
    var with: [String] = []

    @Flag(name: .long, help: "With --sim: what each reward card is worth, per server.")
    var values = false

    func run() throws {
        let content = try contentOptions.load()
        guard let crack = content.crack else { throw ValidationError("content: crack.json is missing") }
        let seed = try seedOption.resolve()
        var servers = crack.run.servers.compactMap(crack.server)
        if let server {
            guard let found = crack.server(server.lowercased()) else {
                let known = crack.servers.map(\.id).joined(separator: ", ")
                throw ValidationError("--server: \"\(server)\" is not one of \(known)")
            }
            servers = [found]
        }
        if !with.isEmpty && (sim == nil || values) {
            throw ValidationError("--with needs --sim, and does not go with --values")
        }
        for card in with where crack.card(card.lowercased()) == nil {
            throw ValidationError("--with: no card \"\(card)\"")
        }
        if let sim {
            guard sim >= 1 else { throw ValidationError("--sim must be at least 1") }
            let deck = crack.starterDeck + with.map { $0.lowercased() }
            let lines =
                values
                ? Self.values(crack, servers: servers, runs: sim, seed: seed)
                : servers.flatMap { server in
                    let report = CrackSimulation(content: crack, server: server, deck: deck).run(runs: sim, seed: seed)
                    return Self.readout(report, server: server, seed: seed) + [""]
                }
            Output.lines(lines)
            return
        }
        throw ValidationError("carrier crack only simulates now (--sim N). Play the crack in Godot.")
    }

    /// The bot report, one line a fact.
    static func readout(_ report: CrackReport, server: CrackServer, seed: UInt64) -> [String] {
        var lines = [
            "\(server.name): \(report.runs) RUNS, SEED \(Seed.display(seed))",
            "CRACKED \(report.cracked)  TRACED \(report.traced)",
            "GUESSES ALLOWED \(report.guessLimit)",
            "MEAN GUESSES \(report.meanGuessesTenths / 10).\(report.meanGuessesTenths % 10)",
            "CARDS PLAYED \(report.cardsPlayed)  HOLDS \(report.holds)",
            "CRACKED WITHIN N GUESSES:",
        ]
        for guesses in stride(from: 1, through: report.guessLimit, by: 1) {
            let count = report.byGuesses[guesses]
            lines.append("  \(guesses < 10 ? " " : "")\(guesses)  \(count)  (\(report.percentWithin(guesses))% BY NOW)")
        }
        return lines
    }

    /// Each reward card added to the starter deck alone: the bot's win rate
    /// with it, against none, per server.
    static func values(_ crack: CrackContent, servers: [CrackServer], runs: Int, seed: UInt64) -> [String] {
        var lines = ["CARD VALUES: \(runs) RUNS, SEED \(Seed.display(seed))", "WIN % WITH THE CARD ADDED, PER SERVER"]
        lines.append("CARD      " + servers.map { String($0.id.prefix(6)).uppercased().padding(7) }.joined())
        func rates(_ deck: [String]) -> [Int] {
            servers.map {
                CrackSimulation(content: crack, server: $0, deck: deck).run(runs: runs, seed: seed).cracked * 100 / runs
            }
        }
        let base = rates(crack.starterDeck)
        lines.append("(NONE)    " + base.map { "\($0)%".padding(7) }.joined())
        var pool: [String] = []
        for card in crack.run.rewardPool where !pool.contains(card) { pool.append(card) }
        for card in pool {
            let label = (crack.card(card)?.label ?? card).padding(10)
            let rows = zip(rates(crack.starterDeck + [card]), base).map { rate, none in
                let delta = rate - none
                return (delta >= 0 ? "+\(delta)" : "\(delta)").padding(7)
            }
            lines.append(label + rows.joined())
        }
        return lines
    }
}

extension String {
    fileprivate func padding(_ width: Int) -> String {
        count >= width ? self : self + String(repeating: " ", count: width - count)
    }
}
