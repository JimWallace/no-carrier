import CarrierCore
import SwiftGodot

/// What makes a crack feel tense: each action's events played out on the
/// freshly drawn screen, and the alarm's pressure while you think.
///
/// The screen is redrawn from the state after every action, so an animation
/// starts from the new screen and works backwards from the events: the last
/// guess's marks are hidden and revealed one slot at a time, the alarm bar
/// is put back to where it was and climbs. Every tween is created on the
/// node it moves, so replacing the screen stops it.
enum CrackAnimator {
    /// The layers over the page: a flash for hits to the alarm, a banner
    /// for the server's moves and the verdict, a red vignette and a warning
    /// for a nearly full alarm. `shaker` is what a shake moves; `layer`
    /// holds what flies over the page (`CardFX`).
    struct Stage {
        let shaker: Control
        let layer: Control
        let flash: ColorRect
        let vignette: Panel
        let banner: Label
        let warning: Label

        static func attach(to holder: Control, shaker: Control) -> Stage {
            func layer(_ color: Color) -> ColorRect {
                let rect = ColorRect()
                rect.color = color
                rect.modulate = Color(r: 1, g: 1, b: 1, a: 0)
                rect.setAnchorsAndOffsetsPreset(.fullRect)
                rect.mouseFilter = .ignore
                holder.addChild(node: rect)
                return rect
            }
            // A thick red frame round the screen's edge, for a full alarm.
            let vignette = Panel()
            let edge = Phosphor.box(fill: Color(r: 0, g: 0, b: 0, a: 0), border: Phosphor.red, width: 18)
            edge.borderBlend = true
            vignette.addThemeStyleboxOverride(name: "panel", stylebox: edge)
            vignette.modulate = Color(r: 1, g: 1, b: 1, a: 0)
            vignette.setAnchorsAndOffsetsPreset(.fullRect)
            vignette.mouseFilter = .ignore
            holder.addChild(node: vignette)
            let flash = layer(Phosphor.red)
            let banner = Phosphor.label("", color: Phosphor.bright, size: 64)
            banner.horizontalAlignment = .center
            banner.verticalAlignment = .center
            banner.setAnchorsAndOffsetsPreset(.fullRect)
            banner.mouseFilter = .ignore
            banner.modulate = Color(r: 1, g: 1, b: 1, a: 0)
            banner.addThemeStyleboxOverride(name: "normal", stylebox: StyleBoxEmpty())
            // A thick dark outline, so a banner reads over anything.
            banner.addThemeConstantOverride(name: "outline_size", constant: 18)
            banner.addThemeColorOverride(name: "font_outline_color", color: Phosphor.background)
            holder.addChild(node: banner)
            let warning = Phosphor.label("TRACE IMMINENT", color: Phosphor.red, size: 22)
            warning.horizontalAlignment = .center
            warning.setAnchorsAndOffsetsPreset(.centerTop)
            warning.offsetTop = 62
            warning.mouseFilter = .ignore
            warning.addThemeConstantOverride(name: "outline_size", constant: 8)
            warning.addThemeColorOverride(name: "font_outline_color", color: Phosphor.background)
            warning.visible = false
            holder.addChild(node: warning)
            return Stage(
                shaker: shaker, layer: holder, flash: flash, vignette: vignette, banner: banner, warning: warning)
        }
    }

    // MARK: - Timing (seconds). The suspense is in these.

    /// Between one slot's verdict and the next.
    static let slotBeat = 0.34
    /// The pause before the counts: the moment of "did it work?"
    static let verdictPause = 0.5

    /// Hides what the events will reveal, before the first frame shows it.
    static func prepare(_ events: [CrackRunEvent], refs: CrackView.Refs, previousAlarm: Int, alarmMax: Int) {
        let crackEvents = events.compactMap { if case .crack(let event) = $0 { event } else { nil } }
        if crackEvents.contains(where: { if case .guessed = $0 { true } else { false } }) {
            for cell in refs.guessCells.last ?? [] { cell.modulate = clear }
            if case let counts?? = refs.guessCounts.last { counts.modulate = clear }
        }
        if crackEvents.contains(where: { if case .drew = $0 { true } else { false } }) {
            for card in refs.hand { card.modulate = clear }
        }
        let raised = crackEvents.contains { event in
            switch event {
            case .guessed, .held: true
            default: false
            }
        }
        if raised {
            refs.alarmBar.value = Double(Swift.min(previousAlarm, alarmMax))
            refs.alarmValue.text = "\(Swift.min(previousAlarm, alarmMax))/\(alarmMax)"
        }
        // The log and the GUESS button are drawn from the new state: the log
        // names the verdict, and LAST CHANCE says how full the alarm is.
        // Both wait for the reveal.
        if raised {
            refs.log.modulate = clear
            refs.guessButton.modulate = clear
        }
    }

    /// Plays the events out, then calls `done`. Returns at once.
    static func run(
        _ events: [CrackRunEvent], refs: CrackView.Refs, stage: Stage, previousAlarm: Int, alarmMax: Int,
        done: @escaping () -> Void
    ) {
        var time = 0.0
        let crackEvents = events.compactMap { if case .crack(let event) = $0 { event } else { nil } }
        let ended = crackEvents.compactMap { if case .ended(let outcome) = $0 { outcome } else { nil } }.first
        for event in crackEvents {
            switch event {
            case .placed(_, let slot, _):
                pop(slot: slot, refs: refs, at: time)
                time += 0.22
            case .swapped(let first, let second):
                pop(slot: first, refs: refs, at: time)
                pop(slot: second, refs: refs, at: time)
                time += 0.22
            case .turned(let slot, _, _):
                squash(slot: slot, refs: refs, at: time)
                time += 0.18
            case .probed(let slot, _):
                blink(refs.known[safe: slot], at: time, times: 3)
                flashTile(refs.slots[safe: slot], color: Phosphor.amber, at: time)
                time += 0.45
            case .learned(let fact):
                show(banner: fact.text, color: Phosphor.amber, size: 34, stage: stage, at: time, hold: 0.7)
                time += bannerTime(hold: 0.7)
            case .debugArmed, .spoofArmed, .overclocked, .shifted, .lockedSlot:
                show(banner: event.line, color: Phosphor.amber, size: 30, stage: stage, at: time, hold: 0.45)
                time += bannerTime(hold: 0.45)
            case .guessed(let guess, let alarm):
                time = reveal(guess, refs: refs, stage: stage, at: time)
                // A guess that cracks the code fills the bar quietly: no
                // flash, no shake. The win is the moment.
                time = raise(
                    from: previousAlarm, to: alarm, max: alarmMax, refs: refs, stage: stage, at: time,
                    quiet: ended == .cracked)
            case .held(let alarm):
                show(banner: "HOLD", color: Phosphor.green, size: 40, stage: stage, at: time, hold: 0.3)
                time = raise(from: previousAlarm, to: alarm, max: alarmMax, refs: refs, stage: stage, at: time + 0.3)
            case .scrambled(let first, let second):
                show(banner: "SCRAMBLE", color: Phosphor.amber, size: 56, stage: stage, at: time, hold: 0.4)
                for slot in [first, second] {
                    wiggle(refs.slots[safe: slot], at: time + 0.15)
                    flashTile(refs.slots[safe: slot], color: Phosphor.amber, at: time + 0.15)
                }
                shake(stage, amplitude: 6, at: time + 0.15, duration: 0.25)
                time += 0.9
            case .rotated:
                show(banner: "CODE ROTATED", color: Phosphor.amber, size: 56, stage: stage, at: time, hold: 0.4)
                for label in refs.known { blink(label, at: time + 0.2, times: 2) }
                shake(stage, amplitude: 8, at: time + 0.15, duration: 0.3)
                time += 0.9
            case .ended(.cracked):
                time = crackedWave(refs: refs, stage: stage, at: time)
            case .ended(.traced):
                time = traced(stage: stage, at: time)
            case .drew:
                for (index, card) in refs.hand.enumerated() {
                    fadeIn(card, at: time + Double(index) * 0.06, scale: 0.85)
                }
                time += 0.2
            default:
                break
            }
        }
        // What `prepare` hid until the verdict.
        if refs.log.modulate.alpha == 0 {
            fadeIn(refs.log, at: time, scale: 1)
            fadeIn(refs.guessButton, at: time, scale: 1.2)
        }
        let tween = stage.shaker.createTween()
        _ = tween.tweenInterval(time: time + 0.15)
        _ = tween.tweenCallback(Callable({ () in done() }))
    }

    /// The pressure that stays on screen while the alarm is high: the bar
    /// pulses from 60%, faster from 80%, where the screen's edges breathe
    /// red and TRACE IMMINENT blinks.
    static func urgency(alarm: Int, max: Int, refs: CrackView.Refs, stage: Stage) {
        pressure(alarm: alarm, max: max, bar: refs.alarmBar, labels: [refs.alarmTitle, refs.alarmValue], stage: stage)
    }

    /// The pressure that stays on screen while the alarm is high: the bar
    /// pulses from 60%, faster from 80%, where the screen's edges breathe
    /// red and TRACE IMMINENT blinks.
    static func pressure(alarm: Int, max: Int, bar: ProgressBar, labels: [Label], stage: Stage) {
        guard max > 0 else { return }
        let percent = alarm * 100 / max
        guard percent >= 60 else { return }
        let fast = percent >= 80
        let beat = fast ? 0.32 : 0.7
        for label in labels { label.addThemeColorOverride(name: "font_color", color: Phosphor.red) }
        loop(bar, bright: Color(r: 1.9, g: 1.3, b: 1.3, a: 1), beat: beat)
        guard fast else { return }
        stage.warning.visible = true
        loop(stage.warning, bright: Color(r: 1, g: 1, b: 1, a: 1), dim: Color(r: 1, g: 1, b: 1, a: 0.15), beat: 0.4)
        loop(stage.vignette, bright: Color(r: 1, g: 1, b: 1, a: 0.9), dim: Color(r: 1, g: 1, b: 1, a: 0.1), beat: 0.55)
    }

    // MARK: - The guess

    /// Each slot is checked in turn: its tile flashes as the server reads
    /// it and the mark lands in the guess list. Then a pause, then the
    /// counts. Returns when the verdict is in.
    private static func reveal(
        _ guess: CrackGuess, refs: CrackView.Refs, stage: Stage, at start: Double
    ) -> Double {
        let cells = refs.guessCells.last ?? []
        var time = start + 0.2
        for slot in guess.symbols.indices {
            let mark = guess.feedback.marks?[slot]
            let color =
                switch mark {
                case .hit: Phosphor.bright
                case .near: Phosphor.amber
                default: Phosphor.green
                }
            flashTile(refs.slots[safe: slot], color: color, at: time)
            fadeIn(cells[safe: slot], at: time, scale: 1.7)
            time += slotBeat
        }
        time += verdictPause
        if case let counts?? = refs.guessCounts.last {
            fadeIn(counts, at: time, scale: 2.0)
            time += 0.35
        }
        if guess.feedback.isBlank {
            show(banner: "NOTHING", color: Phosphor.dim, size: 44, stage: stage, at: time, hold: 0.35)
            time += bannerTime(hold: 0.35)
        }
        return time
    }

    /// The alarm bar climbs, the screen flashes red and shakes: more, the
    /// fuller the alarm.
    private static func raise(
        from: Int, to: Int, max: Int, refs: CrackView.Refs, stage: Stage, at time: Double, quiet: Bool = false
    ) -> Double {
        raiseAlarm(
            bar: refs.alarmBar, value: refs.alarmValue, rise: (from, to, max), stage: stage, at: time, quiet: quiet)
    }

    /// The alarm bar climbs, the screen flashes red and shakes: more, the
    /// fuller the alarm. Quiet: the bar only.
    /// `rise`: the alarm before, after, and its maximum.
    static func raiseAlarm(
        bar: ProgressBar, value: Label, rise: (from: Int, to: Int, max: Int), stage: Stage, at time: Double,
        quiet: Bool = false
    ) -> Double {
        let (from, to, max) = rise
        guard to > from, max > 0 else { return time }
        let tween = bar.createTween()
        _ = tween.tweenInterval(time: time)
        _ = tween.tweenProperty(
            object: bar, property: "value", finalVal: Double(Swift.min(to, max)).toVariant(), duration: 0.45
        )
        .setTrans(.cubic).setEase(.out)
        let text = "\(Swift.min(to, max))/\(max)"
        _ = tween.tweenCallback(Callable({ () in value.text = text }))
        if quiet { return time + 0.2 }
        let level = Double(to) / Double(max)
        let flash = stage.flash.createTween()
        _ = flash.tweenInterval(time: time)
        _ = flash.tweenProperty(
            object: stage.flash, property: "modulate",
            finalVal: Color(r: 1, g: 1, b: 1, a: Float(0.12 + 0.3 * level)).toVariant(), duration: 0.05)
        _ = flash.tweenProperty(object: stage.flash, property: "modulate", finalVal: clear.toVariant(), duration: 0.5)
        shake(stage, amplitude: 3 + 14 * level, at: time, duration: 0.35)
        return time + 0.6
    }

    private static func crackedWave(refs: CrackView.Refs, stage: Stage, at start: Double) -> Double {
        var time = start + 0.1
        for slot in refs.slots.indices {
            // `pop` flashes as it lands; a second flash would fight it.
            pop(slot: slot, refs: refs, at: time)
            time += 0.09
        }
        show(banner: "ACCESS GRANTED", color: Phosphor.bright, size: 72, stage: stage, at: time, hold: 1.2)
        return time + 1.6
    }

    static func traced(stage: Stage, at time: Double) -> Double {
        let flash = stage.flash.createTween()
        _ = flash.tweenInterval(time: time)
        _ = flash.tweenProperty(
            object: stage.flash, property: "modulate", finalVal: Color(r: 1, g: 1, b: 1, a: 0.75).toVariant(),
            duration: 0.08)
        _ = flash.tweenProperty(
            object: stage.flash, property: "modulate", finalVal: Color(r: 1, g: 1, b: 1, a: 0.25).toVariant(),
            duration: 0.9)
        shake(stage, amplitude: 22, at: time, duration: 0.7)
        show(banner: "NO CARRIER", color: Phosphor.red, size: 84, stage: stage, at: time + 0.2, hold: 1.4)
        return time + 2.0
    }

    // MARK: - Small moves

    static var clear: Color { Color(r: 1, g: 1, b: 1, a: 0) }
    static var normal: Color { Color(r: 1, g: 1, b: 1, a: 1) }

    /// A tile slams down: big and bright, then settles.
    private static func pop(slot: Int, refs: CrackView.Refs, at time: Double) {
        guard let tile = refs.slots[safe: slot] else { return }
        tile.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        // Parallel from the start, each move with its own delay: a parallel
        // step after an interval would run alongside the interval instead.
        let tween = tile.createTween().setParallel(true)
        _ = tween.tweenProperty(
            object: tile, property: "scale", finalVal: Vector2(x: 1, y: 1).toVariant(), duration: 0.2
        )
        .from(value: Vector2(x: 1.3, y: 1.3).toVariant()).setTrans(.back).setEase(.out).setDelay(time)
        _ = tween.tweenProperty(object: tile, property: "modulate", finalVal: normal.toVariant(), duration: 0.25)
            .from(value: Color(r: 2, g: 2, b: 2, a: 1).toVariant()).setDelay(time)
    }

    private static func squash(slot: Int, refs: CrackView.Refs, at time: Double) {
        guard let tile = refs.slots[safe: slot] else { return }
        tile.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        let tween = tile.createTween()
        _ = tween.tweenInterval(time: time)
        _ = tween.tweenProperty(
            object: tile, property: "scale", finalVal: Vector2(x: 1, y: 1).toVariant(), duration: 0.16
        )
        .from(value: Vector2(x: 0.1, y: 1).toVariant()).setTrans(.quad).setEase(.out)
    }

    static func flashTile(_ tile: Control?, color: Color, at time: Double) {
        guard let tile else { return }
        let bright = Color(r: color.red * 2.2, g: color.green * 2.2, b: color.blue * 2.2, a: 1)
        let tween = tile.createTween()
        _ = tween.tweenInterval(time: time)
        _ = tween.tweenProperty(object: tile, property: "modulate", finalVal: bright.toVariant(), duration: 0.05)
        _ = tween.tweenProperty(object: tile, property: "modulate", finalVal: normal.toVariant(), duration: 0.28)
    }

    static func fadeIn(_ node: Control?, at time: Double, scale: Float) {
        guard let node else { return }
        // Invisible from when it starts, not from now: a node that should
        // be hidden until then is hidden by `prepare`.
        node.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        let tween = node.createTween().setParallel(true)
        _ = tween.tweenProperty(object: node, property: "modulate", finalVal: normal.toVariant(), duration: 0.08)
            .from(value: clear.toVariant()).setDelay(time)
        _ = tween.tweenProperty(
            object: node, property: "scale", finalVal: Vector2(x: 1, y: 1).toVariant(), duration: 0.22
        )
        .from(value: Vector2(x: scale, y: scale).toVariant()).setTrans(.back).setEase(.out).setDelay(time)
    }

    static func blink(_ node: Control?, at time: Double, times: Int) {
        guard let node else { return }
        let tween = node.createTween()
        _ = tween.tweenInterval(time: time)
        for _ in 0..<times {
            _ = tween.tweenProperty(object: node, property: "modulate", finalVal: clear.toVariant(), duration: 0.06)
            _ = tween.tweenProperty(object: node, property: "modulate", finalVal: normal.toVariant(), duration: 0.06)
        }
    }

    static func wiggle(_ node: Control?, at time: Double) {
        guard let node else { return }
        node.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        let tween = node.createTween()
        _ = tween.tweenInterval(time: time)
        for angle in [0.12, -0.12, 0.08, -0.08, 0.0] {
            _ = tween.tweenProperty(object: node, property: "rotation", finalVal: angle.toVariant(), duration: 0.05)
        }
    }

    /// Jolts the whole screen, `amplitude` pixels, settling over `duration`.
    static func shake(_ stage: Stage, amplitude: Double, at time: Double, duration: Double) {
        let steps = 7
        let tween = stage.shaker.createTween()
        _ = tween.tweenInterval(time: time)
        for step in 0..<steps {
            let fade = 1 - Double(step) / Double(steps)
            let sign: Double = step.isMultiple(of: 2) ? 1 : -1
            let offset = Vector2(x: Float(sign * amplitude * fade), y: Float(-sign * amplitude * fade * 0.5))
            _ = tween.tweenProperty(
                object: stage.shaker, property: "position", finalVal: offset.toVariant(),
                duration: duration / Double(steps))
        }
        _ = tween.tweenProperty(
            object: stage.shaker, property: "position", finalVal: Vector2().toVariant(), duration: 0.04)
    }

    /// How long a banner takes, in, held and out, so the next one starts
    /// after it.
    static func bannerTime(hold: Double) -> Double {
        0.25 + hold + 0.25
    }

    static func show(
        banner text: String, color: Color, size: Int32, stage: Stage, at time: Double, hold: Double
    ) {
        let banner = stage.banner
        let tween = banner.createTween().setParallel(true)
        _ = tween.tweenCallback(
            Callable({ () in
                banner.text = text
                banner.addThemeColorOverride(name: "font_color", color: color)
                banner.addThemeFontSizeOverride(name: "font_size", fontSize: size)
                banner.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
            })
        ).setDelay(time)
        _ = tween.tweenProperty(object: banner, property: "modulate", finalVal: normal.toVariant(), duration: 0.08)
            .setDelay(time)
        _ = tween.tweenProperty(
            object: banner, property: "scale", finalVal: Vector2(x: 1, y: 1).toVariant(), duration: 0.25
        )
        .from(value: Vector2(x: 1.5, y: 1.5).toVariant()).setTrans(.back).setEase(.out).setDelay(time)
        _ = tween.tweenProperty(object: banner, property: "modulate", finalVal: clear.toVariant(), duration: 0.25)
            .setDelay(time + 0.25 + hold)
    }

    static func loop(
        _ node: CanvasItem, bright: Color, dim: Color = Color(r: 1, g: 1, b: 1, a: 1), beat: Double
    ) {
        let tween = node.createTween()
        _ = tween.setLoops()
        _ = tween.tweenProperty(object: node, property: "modulate", finalVal: bright.toVariant(), duration: beat / 2)
        _ = tween.tweenProperty(object: node, property: "modulate", finalVal: dim.toVariant(), duration: beat / 2)
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
