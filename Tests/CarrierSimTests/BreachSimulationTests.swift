import CarrierCore
import CarrierSim
import TestSupport
import Testing

/// The breach bot and its simulation (addendum 04).
@Suite struct BreachSimulationTests {
    let content: BreachContent

    init() throws {
        content = try #require(try BundledContent.load().breach)
    }

    @Test func theSameSeedGivesTheSameReport() {
        let simulation = BreachSimulation(content: content, roleID: "corporate", policy: .nerve(percent: 70))
        #expect(simulation.run(runs: 30, seed: 2) == simulation.run(runs: 30, seed: 2))
    }

    @Test func stoppingEarlyIsTracedLessThanNeverStopping() {
        let early = BreachSimulation(content: content, roleID: "root", policy: .stopAt(2)).run(runs: 200, seed: 2)
        let never = BreachSimulation(content: content, roleID: "root", policy: .reckless).run(runs: 200, seed: 2)
        #expect(early.traced < never.traced)
        #expect(never.kept[content.maxDepth] > early.kept[content.maxDepth])
    }

    @Test func theBotReachesAFootholdOnAKiosk() {
        let report = BreachSimulation(content: content, roleID: "kiosk", policy: .stopAt(1)).run(runs: 100, seed: 2)
        #expect(report.kept[0] < 10)
    }
}
