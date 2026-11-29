import CarrierCore
import CarrierGen
import Foundation
import TestSupport
import Testing

@testable import carrier_cli

/// `carrier replay`: a recorded fight or contract played again through the
/// engines prints the same events and outcome as the engine itself.
@Suite struct ReplayCommandTests {
    let content: ContentPack

    init() throws {
        content = try BundledContent.load()
    }

    @Test func aFightReplayPrintsTheEngineLogAndOutcome() throws {
        let actions: [Action] = [.play(handIndex: 0), .endTurn, .play(handIndex: 0), .logout]
        let replay = FightReplay(carrierVersion: CarrierVersion.current, seed: 1994, role: .neutral, actions: actions)
        let lines = try ReplayCommand.lines(JSONEncoder().encode(replay), content: content, name: "fight.json")

        let engine = Engine(content: content)
        let setup = try SandboxFight.setup(seed: 1994, role: .neutral, payload: nil, content: content)
        var (state, events) = engine.startFight(setup, rules: RuleSet.defaults(content: content, objective: nil))
        for action in actions {
            let (next, more) = engine.apply(action, to: state)
            state = next
            events += more
        }
        let outcome = try #require(state.fight.outcome).rawValue.uppercased()
        #expect(lines == events.map { $0.line(content: content) } + ["4 ACTIONS. OUTCOME: \(outcome)"])
    }

    @Test func aContractReplayPrintsItsLog() throws {
        let replay = ContractReplay(carrierVersion: CarrierVersion.current, seed: 1994, objective: "takeover")
        let lines = try ReplayCommand.lines(JSONEncoder().encode(replay), content: content, name: "contract.json")
        #expect(lines.count > 1)
        #expect(lines.last == "0 ACTIONS. OUTCOME: NONE")
    }

    @Test func aFileThatIsNotAReplayIsRefused() {
        #expect(throws: (any Error).self) {
            try ReplayCommand.lines(Data("{}".utf8), content: content, name: "bad.json")
        }
    }
}
