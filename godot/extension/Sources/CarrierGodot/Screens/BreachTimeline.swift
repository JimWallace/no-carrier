import CarrierCore
import SwiftGodot

/// One action's events laid out in time on the breach screen
/// (`BreachAnimator.run`). `time` is where the next beat starts. After a
/// card has hit (`struck`), its results land as quick pops where they
/// happen instead of banners that hold the screen.
final class BreachTimeline {
    private let refs: BreachView.Refs
    private let play: BreachPlay
    private let stage: CrackAnimator.Stage
    private var time = 0.05
    private var alarm: Int
    private var password: Int
    private var struck = false
    private var endingTurn = false
    /// The hand, which draws the cards and flies the one played.
    private var hand: HandLayer? { refs.hand }

    init(refs: BreachView.Refs, play: BreachPlay, stage: CrackAnimator.Stage, before: BreachAnimator.Before) {
        self.refs = refs
        self.play = play
        self.stage = stage
        alarm = before.alarm
        password = before.password
    }

    /// The clicked card flies to what it hits; the rest waits for the hit.
    func strike(_ launch: CardFX.Launch, events: [BreachEvent]) {
        let (target, tone) = BreachAnimator.target(of: events, refs: refs, play: play)
        let impact = CardFX.strike(launch, target: target, tone: tone, stage: stage, at: 0.02, hand: hand)
        struck = true
        time = impact + CardFX.hitStop
    }

    /// END TURN lights up, and the turn's end takes the screen before the
    /// sysop moves; the new turn is called out when it starts.
    func endTurn(_ turn: Int) {
        endingTurn = true
        CrackAnimator.flashTile(refs.endTurn, color: Phosphor.bright, at: time)
        CrackAnimator.blink(refs.endTurn, at: time + 0.35, times: 2)
        banner("END OF TURN \(turn)", Phosphor.amber, size: 64, hold: 0.4)
    }

    func play(_ event: BreachEvent) {
        switch event {
        case .ran(let card, let gained, let value): ran(card, gained: gained, alarm: value)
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
                CrackAnimator.flashTile(view, color: Phosphor.bright, at: time + 0.05)
            }
            time += 0.2
            banner("\(prize) IN REACH", Phosphor.bright, size: 52, hold: 0.45)
        case .banked(let prize):
            banner("\(prize) BANKED", Phosphor.green, size: 40, hold: 0.3)
        case .chipped(let by, let amount, _): chipped(by: by, amount: amount)
        case .passwordCracked:
            CrackAnimator.shake(stage, amplitude: 6, at: time, duration: 0.2)
            banner("PASSWORD CRACKED", Phosphor.bright, size: 60, hold: 0.45)
        case .primed(let card):
            if struck {
                pop("ARMED", on: refs.password, Phosphor.bright, size: 30)
            } else {
                banner("\(card): SET UP", Phosphor.bright, size: 44, hold: 0.25)
            }
        case .installed(let card):
            CrackAnimator.blink(refs.running, at: time, times: 2)
            if struck {
                pop("\(card) RUNNING", on: refs.running, Phosphor.green, size: 24)
            } else {
                banner("\(card) RUNNING", Phosphor.green, size: 44, hold: 0.25)
            }
        case .daemonFired(let card, let gained):
            CrackAnimator.blink(refs.running, at: time, times: 2)
            banner(
                "\(card): " + (gained.isEmpty ? "UNLOADED" : gained.joined(separator: ", ")), Phosphor.bright,
                size: 48, hold: 0.4)
        case .pivoted:
            if struck {
                pop("HALF NOISE", on: refs.alarmBar, Phosphor.green, size: 26)
            } else {
                banner("PIVOT: HALF NOISE", Phosphor.green, size: 44, hold: 0.25)
            }
        default:
            playServer(event)
        }
    }

    /// What a card promised: energy next turn, or the alarm down.
    private func playPromise(_ event: BreachEvent) {
        switch event {
        case .energyBanked(let amount):
            pop("+\(amount) ENERGY NEXT TURN", on: refs.window, Phosphor.bright, size: 24)
            time += 0.3
        case .alarmScrubbed(let amount):
            pop("ALARM -\(amount)", on: refs.alarmBar, Phosphor.green, size: 26)
            time += 0.3
        case .sysopWeakened(let region, let amount):
            if let panel = panel(region) { pop("SYSOP -\(amount)", on: panel, Phosphor.bright, size: 26) }
            time += 0.3
        default:
            break
        }
    }

    /// The sysop, the end of the breach, and the turn's draw.
    private func playServer(_ event: BreachEvent) {
        switch event {
        case .turnStarted(let turn, let energy) where endingTurn:
            banner("TURN \(turn)  ENERGY \(energy)", Phosphor.bright, size: 48, hold: 0.3)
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
        case .ended(.traced, _), .ended(.timeUp, _):
            time = CrackAnimator.traced(stage: stage, at: time)
        case .aftermath(let lines):
            for line in lines {
                banner(line, line.hasPrefix("LOUD") ? Phosphor.red : Phosphor.amber, size: 40, hold: 0.6)
            }
        case .ruleRevealed(let region, let rule, let text):
            if let panel = panel(region) { CrackAnimator.flashTile(panel, color: Phosphor.amber, at: time) }
            banner("\(region): \(rule)\n\(text)", Phosphor.amber, size: 44, hold: 0.7)
        case .programRun(let uid, _, _, let power):
            if let chip = unit(uid) {
                CrackAnimator.fadeIn(chip, at: time, scale: 1.6)
                CrackAnimator.flashTile(chip, color: Phosphor.bright, at: time + 0.05)
                pop("PWR \(power)", on: chip, Phosphor.bright, size: 28)
            }
            time += 0.2
        case .trapSprung(let card, let region):
            if let panel = panel(region) { CrackAnimator.flashTile(panel, color: Phosphor.red, at: time) }
            CrackAnimator.shake(stage, amplitude: 10, at: time, duration: 0.3)
            banner("HONEYPOT\n\(card) DELETED", Phosphor.red, size: 52, hold: 0.5)
        case .sysopWillPlay(let plays) where !plays.isEmpty:
            CrackAnimator.blink(refs.sysopRig, at: time, times: 2)
        case .sysopPlays(let card, let region):
            if let region, let panel = panel(region) { CrackAnimator.flashTile(panel, color: Phosphor.amber, at: time) }
            banner("SYSOP: \(card)" + (region.map { "\n> \($0)" } ?? ""), Phosphor.amber, size: 52, hold: 0.45)
        case .iceUp(let uid, _, _, _):
            if let chip = unit(uid) {
                CrackAnimator.fadeIn(chip, at: time, scale: 1.6)
                CrackAnimator.flashTile(chip, color: Phosphor.amber, at: time + 0.05)
            }
            time += 0.25
        case .programDeleted(_, let name, let region), .iceDeleted(_, let name, let region):
            if let panel = panel(region) {
                CrackAnimator.flashTile(panel, color: Phosphor.red, at: time)
                pop("\(name) DELETED", on: panel, Phosphor.red, size: 30)
            }
            CrackAnimator.shake(stage, amplitude: 8, at: time, duration: 0.25)
            time += 0.45
        case .iceStolen(_, let name, let region):
            if let panel = panel(region) {
                CrackAnimator.flashTile(panel, color: Phosphor.bright, at: time)
                pop("\(name) IS YOURS", on: panel, Phosphor.bright, size: 30)
            }
            time += 0.45
        case .weakened(let region, let amount):
            if let panel = panel(region) {
                CrackAnimator.flashTile(panel, color: Phosphor.red, at: time)
                pop("YOUR PROGRAMS -\(amount)", on: panel, Phosphor.red, size: 30)
            }
            time += 0.45
        case .trapSet(let region):
            if let panel = panel(region) { pop("HONEYPOT SET", on: panel, Phosphor.red, size: 28) }
            time += 0.35
        case .grew(let uid, _, _, let power):
            if let chip = unit(uid) { pop("GROWS TO \(power)", on: chip, Phosphor.bright, size: 24) }
            time += 0.3
        case .traitFound(let name, let text, let how):
            CrackAnimator.flashTile(refs.sysopRig, color: Phosphor.amber, at: time)
            CrackAnimator.shake(stage, amplitude: 6, at: time, duration: 0.2)
            banner("SYSOP TRAIT FOUND\n\(name)\n\(text)\n(\(how))", Phosphor.amber, size: 40, hold: 0.9)
        case .traitFired(let name):
            pop(name, on: refs.sysopRig, Phosphor.amber, size: 26)
            time += 0.3
        case .rigLearned(let lines):
            CrackAnimator.blink(refs.sysopRig, at: time, times: 2)
            banner("SYSOP RIG\n" + lines.joined(separator: "\n"), Phosphor.amber, size: 34, hold: 0.5)
        case .windowClosed(let held, let needed):
            CrackAnimator.blink(refs.window, at: time, times: 3)
            banner(
                "WINDOW CLOSED\nYOU HOLD \(held.count), NEED \(needed)",
                held.count >= needed ? Phosphor.bright : Phosphor.red,
                size: 60, hold: 0.8)
        case .drew:
            // The cards fly in from the draw pile; the next beat starts as
            // the last one leaves it.
            let landed = hand?.deal(at: time) ?? 0
            time = Swift.max(time + 0.2, time + landed - HandLayer.Timing.draw)
        default:
            playPromise(event)
        }
    }

    /// New access lands chip by chip. After a hit each chip slams in with
    /// its name popping out of it, at once; otherwise the program's name
    /// takes the screen first.
    private func ran(_ card: String, gained: [String], alarm value: Int) {
        if !struck {
            banner(card, Phosphor.green, size: 44, hold: 0.2)
        }
        for chip in refs.chips where gained.contains(play.content.label(access: chip.id)) {
            CrackAnimator.fadeIn(chip.view, at: time, scale: struck ? 2.2 : 1.8)
            CrackAnimator.flashTile(chip.view, color: Phosphor.bright, at: time + 0.05)
            if struck {
                pop("+" + play.content.label(access: chip.id), on: chip.view, Phosphor.bright, size: 24)
            }
            time += struck ? 0.08 : 0.22
        }
        raise(to: value)
    }

    private func chipped(by: String, amount: Int) {
        password = Swift.max(0, password - amount)
        let bar = refs.password
        let tween = bar.createTween()
        _ = tween.tweenInterval(time: time)
        _ = tween.tweenProperty(object: bar, property: "value", finalVal: Double(password).toVariant(), duration: 0.3)
            .setTrans(.cubic).setEase(.out)
        CrackAnimator.flashTile(refs.password, color: Phosphor.amber, at: time)
        if struck {
            pop("-\(amount)", on: refs.password, Phosphor.amber, size: 40)
            time += 0.15
        } else {
            banner("\(by): PASSWORD -\(amount)", Phosphor.amber, size: 40, hold: 0.25)
        }
    }

    private func panel(_ region: String) -> Control? { refs.regions.first { $0.name == region }?.panel }
    private func unit(_ uid: Int) -> Control? { refs.units.first { $0.uid == uid }?.view }

    func finish(_ done: @escaping () -> Void) {
        if refs.log.modulate.alpha == 0 {
            CrackAnimator.fadeIn(refs.log, at: time, scale: 1)
            CrackAnimator.fadeIn(refs.jackOut, at: time, scale: 1.3)
        }
        let tween = stage.shaker.createTween()
        _ = tween.tweenInterval(time: time + 0.15)
        _ = tween.tweenCallback(Callable({ () in done() }))
    }

    // MARK: - Beats

    private func raise(to value: Int) {
        time = CrackAnimator.raiseAlarm(
            bar: refs.alarmBar, value: refs.alarmValue, rise: (alarm, value, play.content.alarm.max), stage: stage,
            at: time)
        alarm = Swift.max(alarm, value)
    }

    /// The region breach lets the board speak: no banners or pop-up text,
    /// only the cards, the flashes and the motion (the maintainer, after the
    /// third video).
    private var quiet: Bool { play.state.board != nil }

    private func banner(_ text: String, _ color: Color, size: Int32 = 48, hold: Double = 0.35) {
        guard !quiet else {
            time += 0.25
            return
        }
        CrackAnimator.show(banner: text, color: color, size: size, stage: stage, at: time, hold: hold)
        time += CrackAnimator.bannerTime(hold: hold)
    }

    /// A result popping out of the control it changed, above it.
    private func pop(_ text: String, on control: Control, _ color: Color, size: Int32) {
        guard !quiet else { return }
        let rect = control.getGlobalRect()
        let point = Vector2(x: rect.getCenter().x, y: rect.position.y - Float(size) / 2)
        CardFX.pop(text, at: point, color: color, size: size, layer: stage.layer, at: time)
    }
}
