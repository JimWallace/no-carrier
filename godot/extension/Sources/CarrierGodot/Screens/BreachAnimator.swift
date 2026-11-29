import CarrierCore
import SwiftGodot

/// The breach's events played out on the freshly drawn screen, as for the
/// crack (`CrackAnimator`, whose stage and small moves it shares): what an
/// action changed is hidden first, then revealed in order. A played card
/// flies to what it hits first (`CardFX`), new access lands chip by chip, a
/// new depth lights its stage, the alarm climbs, and the sysop's moves hit
/// hard. The order and timing are in `BreachTimeline`.
enum BreachAnimator {
    typealias Stage = CrackAnimator.Stage

    /// What the screen showed before the action, and the card clicked.
    struct Before {
        var alarm: Int
        var password: Int
        var launch: CardFX.Launch?
        /// The turn that END TURN just ended, if the action was END TURN.
        var endedTurn: Int?
        /// The region breach's locks before the action.
        var regionLeft: [Int]?
    }

    /// Hides what the events will reveal, before the first frame shows it.
    static func prepare(_ events: [BreachEvent], refs: BreachView.Refs, play: BreachPlay, before: Before) {
        var gained: [String] = []
        var depths: [Int] = []
        var noisy = false
        for event in events {
            switch event {
            case .ran(_, let labels, _):
                gained += labels
                noisy = true
            case .reachedDepth(let depth, _): depths.append(depth)
            case .fizzled, .sysopActs: noisy = true
            case .chipped: refs.password.value = Double(before.password)
            case .regionHit(let region, _, _, _):
                if let index = refs.regions.firstIndex(where: { $0.name == region }),
                    let left = before.regionLeft?[safe: index]
                {
                    refs.regions[index].bar.value = Double(left)
                }
            default: break
            }
        }
        for chip in refs.chips where gained.contains(play.content.label(access: chip.id)) {
            chip.view.modulate = CrackAnimator.clear
        }
        for stage in refs.stages where depths.contains(stage.depth) {
            stage.view.modulate = CrackAnimator.clear
        }
        if noisy {
            let max = play.content.alarm.max
            refs.alarmBar.value = Double(min(before.alarm, max))
            refs.alarmValue.text = "\(min(before.alarm, max))/\(max)"
            refs.log.modulate = CrackAnimator.clear
            refs.jackOut.modulate = CrackAnimator.clear
        }
    }

    /// Plays the events out, then calls `done`. Returns at once.
    static func run(
        _ events: [BreachEvent], refs: BreachView.Refs, play: BreachPlay, stage: Stage, before: Before,
        done: @escaping () -> Void
    ) {
        let timeline = BreachTimeline(refs: refs, play: play, stage: stage, before: before)
        if let launch = before.launch {
            timeline.strike(launch, events: events)
        }
        if let turn = before.endedTurn {
            timeline.endTurn(turn)
        }
        for event in events {
            timeline.play(event)
        }
        timeline.finish(done)
    }

    /// What a played card flies at, read from what it did: the access it
    /// gained, the password meter, RAM, what it found out.
    static func target(of events: [BreachEvent], refs: BreachView.Refs, play: BreachPlay) -> (Control?, CardFX.Tone) {
        for event in events {
            switch event {
            case .fizzled: return (refs.properties, .fail)
            case .ran(_, let gained, _) where !gained.isEmpty:
                let chip = refs.chips.first { gained.contains(play.content.label(access: $0.id)) }
                return (chip?.view, .hit)
            case .chipped, .primed: return (refs.password, .chip)
            case .regionHit(let region, _, _, _):
                return (refs.regions.first { $0.name == region }?.bar, .chip)
            case .installed: return (refs.running, .install)
            case .revealed: return (refs.properties, .hit)
            case .pivoted: return (refs.alarmBar, .hit)
            default: continue
            }
        }
        return (refs.stages.first?.view, .hit)
    }
}
