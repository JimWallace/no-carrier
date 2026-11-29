import CarrierCore
import SwiftGodot

/// The breach's events played out on the freshly drawn screen, as for the
/// crack (`CrackAnimator`, whose stage and small moves it shares): what an
/// action changed is hidden first, then revealed in order. Each program
/// runs with its name, new access lands chip by chip, a new depth lights
/// its stage, the alarm climbs, and the sysop's moves hit hard.
enum BreachAnimator {
    typealias Stage = CrackAnimator.Stage

    /// Hides what the events will reveal, before the first frame shows it.
    static func prepare(
        _ events: [BreachEvent], refs: BreachView.Refs, play: BreachPlay, previousAlarm: Int, previousPassword: Int
    ) {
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
            case .chipped: refs.password.value = Double(previousPassword)
            default: break
            }
        }
        for chip in refs.chips where gained.contains(play.content.label(access: chip.id)) {
            chip.view.modulate = CrackAnimator.clear
        }
        for stage in refs.stages where depths.contains(stage.depth) {
            stage.view.modulate = CrackAnimator.clear
        }
        if events.contains(where: { if case .drew = $0 { true } else { false } }) {
            for card in refs.hand { card.modulate = CrackAnimator.clear }
        }
        if noisy {
            let max = play.content.alarm.max
            refs.alarmBar.value = Double(min(previousAlarm, max))
            refs.alarmValue.text = "\(min(previousAlarm, max))/\(max)"
            refs.log.modulate = CrackAnimator.clear
            refs.jackOut.modulate = CrackAnimator.clear
        }
    }

    /// Slides the password meter down to `value`, starting at `time`.
    private static func slide(_ bar: ProgressBar, to value: Int, at time: Double) {
        let tween = bar.createTween()
        _ = tween.tweenInterval(time: time)
        _ = tween.tweenProperty(object: bar, property: "value", finalVal: Double(value).toVariant(), duration: 0.35)
            .setTrans(.cubic).setEase(.out)
    }

    static func run(
        _ events: [BreachEvent], refs: BreachView.Refs, play: BreachPlay, stage: Stage,
        previous: (alarm: Int, password: Int), done: @escaping () -> Void
    ) {
        let previousAlarm = previous.alarm
        var password = previous.password
        let max = play.content.alarm.max
        var alarm = previousAlarm
        var time = 0.05
        func raise(to value: Int, quiet: Bool = false) {
            time = CrackAnimator.raiseAlarm(
                bar: refs.alarmBar, value: refs.alarmValue, rise: (alarm, value, max), stage: stage, at: time,
                quiet: quiet)
            alarm = Swift.max(alarm, value)
        }
        func banner(_ text: String, _ color: Color, size: Int32 = 48, hold: Double = 0.35) {
            CrackAnimator.show(banner: text, color: color, size: size, stage: stage, at: time, hold: hold)
            time += CrackAnimator.bannerTime(hold: hold)
        }
        for event in events {
            switch event {
            case .ran(let card, let gained, let value):
                banner(card, Phosphor.green, size: 44, hold: 0.2)
                for chip in refs.chips where gained.contains(play.content.label(access: chip.id)) {
                    CrackAnimator.fadeIn(chip.view, at: time, scale: 1.8)
                    CrackAnimator.flashTile(chip.view, color: Phosphor.bright, at: time + 0.05)
                    time += 0.22
                }
                raise(to: value)
            case .fizzled(let card, let because, let value):
                banner("\(card) FAILS\n\(because)", Phosphor.red, size: 44, hold: 0.6)
                CrackAnimator.shake(stage, amplitude: 10, at: time - 0.9, duration: 0.3)
                raise(to: value)
            case .revealed(let found):
                CrackAnimator.blink(refs.properties, at: time, times: 3)
                banner("FOUND: " + found.joined(separator: ", "), Phosphor.amber, size: 30, hold: 0.5)
            case .reachedDepth(let depth, let prize):
                if let view = refs.stages.first(where: { $0.depth == depth })?.view {
                    CrackAnimator.fadeIn(view, at: time, scale: 1.4)
                }
                time += 0.2
                banner("\(prize) IN REACH", Phosphor.bright, size: 52, hold: 0.45)
            case .banked(let prize):
                banner("\(prize) BANKED", Phosphor.green, size: 40, hold: 0.3)
            case .sysopPlans:
                CrackAnimator.blink(refs.sysop, at: time, times: 2)
            case .sysopActs(let label, let removed, let value):
                banner("SYSOP " + label, Phosphor.red, size: 52, hold: 0.45)
                if !removed.isEmpty {
                    CrackAnimator.shake(stage, amplitude: 12, at: time, duration: 0.3)
                    banner("LOST " + removed.joined(separator: ", "), Phosphor.red, size: 44, hold: 0.45)
                }
                raise(to: value)
            case .ended(.rooted, _):
                for (index, stage) in refs.stages.enumerated() {
                    CrackAnimator.fadeIn(stage.view, at: time + Double(index) * 0.12, scale: 1.3)
                }
                time += 0.5
                banner("ROOT ACCESS", Phosphor.amber, size: 88, hold: 1.2)
            case .ended(.jackedOut, let prize):
                banner("JACKED OUT\n" + (prize ?? "NOTHING"), Phosphor.bright, size: 60, hold: 1.0)
            case .ended(.traced, _):
                time = CrackAnimator.traced(stage: stage, at: time)
            case .chipped(let by, let amount, _):
                password = Swift.max(0, password - amount)
                slide(refs.password, to: password, at: time)
                CrackAnimator.flashTile(refs.password, color: Phosphor.amber, at: time)
                banner("\(by): PASSWORD -\(amount)", Phosphor.amber, size: 40, hold: 0.25)
            case .passwordCracked:
                CrackAnimator.shake(stage, amplitude: 6, at: time, duration: 0.2)
                banner("PASSWORD CRACKED", Phosphor.bright, size: 60, hold: 0.45)
            case .primed(let card):
                banner("\(card): SET UP", Phosphor.bright, size: 44, hold: 0.25)
            case .installed(let card):
                CrackAnimator.blink(refs.running, at: time, times: 2)
                banner("\(card) RUNNING", Phosphor.green, size: 44, hold: 0.25)
            case .daemonFired(let card, let gained):
                CrackAnimator.blink(refs.running, at: time, times: 2)
                banner(
                    "\(card): " + (gained.isEmpty ? "UNLOADED" : gained.joined(separator: ", ")), Phosphor.bright,
                    size: 48, hold: 0.4)
            case .pivoted:
                banner("PIVOT: HALF NOISE", Phosphor.green, size: 44, hold: 0.25)
            case .aftermath(let lines):
                for line in lines {
                    banner(line, line.hasPrefix("LOUD") ? Phosphor.red : Phosphor.amber, size: 40, hold: 0.6)
                }
            case .drew:
                for (index, card) in refs.hand.enumerated() {
                    CrackAnimator.fadeIn(card, at: time + Double(index) * 0.06, scale: 0.85)
                }
                time += 0.2
            default:
                break
            }
        }
        if refs.log.modulate.alpha == 0 {
            CrackAnimator.fadeIn(refs.log, at: time, scale: 1)
            CrackAnimator.fadeIn(refs.jackOut, at: time, scale: 1.3)
        }
        let tween = stage.shaker.createTween()
        _ = tween.tweenInterval(time: time + 0.15)
        _ = tween.tweenCallback(Callable({ () in done() }))
    }
}
