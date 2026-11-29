import CarrierCore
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
}
