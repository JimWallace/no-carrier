import ArgumentParser
import CarrierCore
import CarrierGen
import CarrierSim
import CarrierTerminal

/// `carrier breach`: the attack-chain prototype (addendum 04). One server,
/// built from its OS and role; go as deep as you dare, then jack out.
struct BreachCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "breach",
        abstract: "Break into one server, link by link (prototype).",
        discussion: "N runs hand card N; E ends the turn and discards the hand; J jacks out with the prize shown; HELP."
    )

    @OptionGroup var seedOption: SeedOption
    @OptionGroup var contentOptions: ContentOptions

    @Option(name: .long, help: "The server: kiosk, corporate or root.")
    var role = "corporate"

    @Option(name: .long, help: "Play this many breaches with a bot per stopping rule, and report.")
    var sim: Int?

    @Option(name: .long, help: "Owned neighbours (0 to the most a role rolls), instead of the role's roll.")
    var owned: Int?

    func run() throws {
        let pack = try contentOptions.load()
        guard let breach = pack.breach else {
            throw ValidationError("content: breach.json is missing")
        }
        guard breach.role(role.lowercased()) != nil else {
            throw ValidationError("--role: \"\(role)\" is not one of " + breach.roles.map(\.id).joined(separator: ", "))
        }
        let mostOwned = breach.roles.map(\.ownedNeighbours.max).max() ?? 0
        if let owned, owned < 0 || owned > mostOwned {
            throw ValidationError("--owned: \(owned) is not 0 to \(mostOwned)")
        }
        let seed = try seedOption.resolve()
        let style = Phosphor.forStandardOutput()
        if let sim {
            let lines = Self.report(breach, role: role.lowercased(), runs: sim, seed: seed, owned: owned)
            Output.write(style.screen(lines) + "\n")
            return
        }
        var session = BreachSession(
            engine: BreachEngine(content: breach), seed: seed, roleID: role.lowercased(), owned: owned,
            rig: { BreachRigGenerator(content: pack).generate(seed: seed, server: $0) })
        Output.write(style.screen(BreachScreen(session: session, style: style).lines(prompt: nil)) + "\n")
        while !session.state.isOver, let line = readLine() {
            if !session.submit(line) { break }
            Output.write(style.screen(BreachScreen(session: session, style: style).lines(prompt: nil)) + "\n")
        }
        let prize = session.engine.prize(of: session.state)?.name ?? "NOTHING"
        Output.write(
            style.screen(["", "KEPT: \(prize)", "AGAIN: carrier breach --role \(role) --seed \(Seed.display(seed))"])
                + "\n")
    }

    /// Each stopping rule against the same seeds: what it kept, how often
    /// it was traced.
    static func report(_ breach: BreachContent, role: String, runs: Int, seed: UInt64, owned: Int?) -> [String] {
        let policies: [BreachBot.Policy] = [.stopAt(1), .stopAt(2), .stopAt(3), .nerve(percent: 70), .reckless]
        var lines = [
            "BREACH SIM: \(role.uppercased()), \(runs) RUNS",
            "KEPT: " + breach.prizes.map(\.name).joined(separator: "/"),
        ]
        for policy in policies {
            let report = BreachSimulation(content: breach, roleID: role, policy: policy, owned: owned)
                .run(runs: runs, seed: seed)
            let kept = report.kept.dropFirst().map { "\(report.percent($0))" }.joined(separator: "/")
            lines.append("\(policy)")
            lines.append(
                "  KEPT% \(kept) NONE \(report.percent(report.kept[0]))  TRACED \(report.percent(report.traced))")
        }
        return lines
    }
}
