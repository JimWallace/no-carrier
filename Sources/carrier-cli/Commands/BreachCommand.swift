import ArgumentParser
import CarrierCore
import CarrierGen
import CarrierSim

/// `carrier breach --sim N`: bots play the attack-chain prototype
/// (addendum 04) and report, for tuning. The breach is played in Godot.
struct BreachCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "breach",
        abstract: "Simulate the breach with bots, per stopping rule (--sim N). Play it in Godot."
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
        if let sim {
            Output.lines(Self.report(breach, role: role.lowercased(), runs: sim, seed: seed, owned: owned))
            return
        }
        throw ValidationError("carrier breach only simulates now (--sim N). Play the breach in Godot.")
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
