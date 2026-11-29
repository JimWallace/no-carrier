import ArgumentParser
import CarrierCore
import CarrierGen
import Foundation

/// `carrier replay <file>`: plays a recorded fight or contract again through
/// the engines and prints its event log, so a bug can be reproduced (kickoff
/// §8, "Replays").
struct ReplayCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "replay",
        abstract: "Play a recorded fight or contract again and print its log."
    )

    @Argument(help: "A fight or contract replay file.")
    var file: String

    @OptionGroup var contentOptions: ContentOptions

    func run() throws {
        let data: Data
        do {
            data = try Data(contentsOf: URL(fileURLWithPath: file))
        } catch {
            throw ValidationError("\(file): cannot read it (\(error.localizedDescription))")
        }
        Output.lines(try Self.lines(data, content: try contentOptions.load(), name: file))
    }

    /// The replay's notes, its event log, and a closing line with the count
    /// of actions and the outcome.
    static func lines(_ data: Data, content: ContentPack, name: String) throws -> [String] {
        if let probe = try? JSONDecoder().decode(ReplayKind.self, from: data), probe.kind == ContractReplay.kindName {
            return try contractLines(data, content: content, name: name)
        }
        let replay: FightReplay
        do {
            replay = try JSONDecoder().decode(FightReplay.self, from: data)
        } catch {
            throw ValidationError("\(name): not a replay file (\(error))")
        }
        guard replay.format == FightReplay.currentFormat else {
            throw ValidationError(
                "\(name): replay format \(replay.format); this build reads \(FightReplay.currentFormat)")
        }
        let setup = try SandboxFight.setup(
            seed: replay.seed, role: replay.role, payload: replay.payload, content: content)
        // A replay from before rule sets ran under the base rules.
        let defaults = RuleSet.defaults(content: content, objective: nil)
        let rules = replay.rules ?? defaults
        let engine = Engine(content: content)
        var (state, events) = engine.startFight(setup, rules: rules)
        for action in replay.actions {
            let (next, more) = engine.apply(action, to: state)
            state = next
            events += more
        }
        let outcome = state.fight.outcome?.rawValue.uppercased() ?? "NONE"
        return notes(replay.carrierVersion, rules: rules, defaults: defaults)
            + events.map { $0.line(content: content) }
            + ["\(replay.actions.count) ACTIONS. OUTCOME: \(outcome)"]
    }

    private static func contractLines(_ data: Data, content: ContentPack, name: String) throws -> [String] {
        let replay: ContractReplay
        do {
            replay = try JSONDecoder().decode(ContractReplay.self, from: data)
        } catch {
            throw ValidationError("\(name): not a contract replay (\(error))")
        }
        guard replay.format == ContractReplay.currentFormat else {
            throw ValidationError(
                "\(name): replay format \(replay.format); this build reads \(ContractReplay.currentFormat)")
        }
        let network = try NetworkGenerator(content: content).generate(seed: replay.seed)
        let objective = try ObjectiveOption.find(replay.objective, in: content)
        // A replay from before rule sets ran under the objective's defaults.
        let defaults = RuleSet.defaults(content: content, objective: objective)
        let rules = replay.rules ?? defaults
        let engine = ContractEngine(content: content)
        var (state, events) = engine.start(seed: replay.seed, network: network, objective: objective, rules: rules)
        for action in replay.actions {
            let (next, more) = engine.apply(action, to: state)
            state = next
            events += more
        }
        let outcome = state.outcome.map { String(describing: $0).uppercased() } ?? "NONE"
        return notes(replay.carrierVersion, rules: rules, defaults: defaults)
            + events.map { $0.line(content: content) }
            + ["\(replay.actions.count) ACTIONS. OUTCOME: \(outcome)"]
    }

    private static func notes(_ version: String, rules: RuleSet, defaults: RuleSet) -> [String] {
        var notes: [String] = []
        if version != CarrierVersion.current {
            notes.append("RECORDED BY \(version), THIS IS \(CarrierVersion.current). IT MAY DIVERGE.")
        }
        return notes + RulesReadout.replayNotes(rules, defaults: defaults)
    }
}

/// Reads only the `kind` field, to tell a contract replay from a fight one.
private struct ReplayKind: Decodable {
    let kind: String?
}
