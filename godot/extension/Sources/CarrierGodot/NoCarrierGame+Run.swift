import CarrierCore
import CarrierGen
import SwiftGodot

/// The run of breaches (`BreachRun`): what comes after a breach ends.
extension NoCarrierGame {
    /// The next server's name after `play` ended, or nil when the run is
    /// over (a trace, or the last server).
    func nextServer(after play: BreachPlay) -> String? {
        guard let run = breachRun, !run.endsRun(play.state.outcome, content: play.content) else { return nil }
        var next = run
        next.advance(adding: nil)
        let role = next.role(play.content)
        return play.content.role(role)?.name ?? role.uppercased()
    }

    /// The end of a breach: a program to pick for the next server, or a new
    /// run. `next` starts the next breach.
    func breachEnded(_ play: BreachPlay, next: @escaping () -> Void) -> Control {
        BreachOverlay.ended(
            play, next: nextServer(after: play),
            pick: { [weak self] program in
                self?.breachRun?.advance(adding: program)
                next()
            },
            again: { [weak self] in
                self?.breachRun?.restart(play.content)
                next()
            })
    }

    /// Starts the run's next breach, with the run's deck.
    func newBreach(seed: UInt64?) {
        guard let pack = content, let content = pack.breach else {
            show(message: "CONTENT ERROR\nBREACH.JSON IS MISSING")
            return
        }
        if let unknown = breachDeck?.first(where: { content.card($0) == nil }) {
            show(message: "CONTENT ERROR\nNO CARD \(unknown.uppercased()) FOR --DECK")
            return
        }
        let startDeck = breachDeck ?? (breachRegions ? content.regions?.starterDeck : nil)
        let run = breachRun ?? BreachRun(content: content, fixedRole: breachRole, deck: startDeck)
        breachRun = run
        let role = run.role(content)
        guard content.role(role) != nil else {
            show(message: "CONTENT ERROR\nBREACH.JSON HAS NO ROLE \(role.uppercased())")
            return
        }
        let seed = seed ?? UInt64(GD.randi()) << 32 | UInt64(GD.randi())
        let generator = BreachRigGenerator(content: pack)
        let play = BreachPlay(
            content: content, seed: seed, roleID: role, deck: run.deck, owned: breachOwned, regions: breachRegions
        ) {
            generator.generate(seed: seed, server: $0)
        }
        consoleBooted = false
        breach = play
        ambient = AmbientFeed(play: play)
        dropHand()
    }

    /// The server panel's lines whose value the action just showed.
    static func learned(before: BreachPlay, after: BreachPlay) -> [String] {
        let old = before.engine.serverPanel(before.state)
        return after.engine.serverPanel(after.state).compactMap { spec in
            guard spec.value != nil, old.first(where: { $0.label == spec.label })?.value != spec.value else {
                return nil
            }
            return spec.label
        }
    }
}
