import CarrierCore
import Foundation
import SwiftGodot

/// What makes a program feel powerful to run: a card lifts and glows under
/// the mouse; played, it snaps to what it hits (an access chip, the
/// password meter, RAM), and the hit lands with a ring, a burst of code, a
/// kick of the screen in proportion to the card, and a beat of hit-stop. A
/// refused card shakes and says why at once.
///
/// The screen is rebuilt after the click, so the flying card is a copy,
/// drawn where the clicked card was, on the stage's top layer.
enum CardFX {
    /// The card that was clicked: how it looked, where it was, how hard it
    /// hits (0 to 10), and the scraps of code it throws.
    struct Launch {
        let index: Int
        let model: BreachCardView.Model
        let rect: Rect2
        let power: Int
        let tokens: [String]
    }

    enum Tone {
        case hit, chip, fail, install, drop

        var color: Color {
            switch self {
            case .hit: Phosphor.bright
            case .chip: Phosphor.amber
            case .fail: Phosphor.red
            case .install: Phosphor.green
            case .drop: Phosphor.dim
            }
        }
    }

    // MARK: - Timing (seconds). Short, so play stays quick.

    /// The card gathers itself.
    static let windUp = 0.07
    /// The card flies to its target.
    static let flight = 0.17
    /// Everything stops for a moment as it hits.
    static let hitStop = 0.07

    /// How hard a card hits, 0 to 10: what it costs and how loud it is,
    /// and what it got.
    static func power(of card: BreachCard, events: [BreachEvent]) -> Int {
        var power = card.cost * 2 + card.loud
        for event in events {
            switch event {
            case .ran(_, let gained, _): power += 2 * gained.count
            case .chipped(_, let amount, _): power += amount / 3
            case .passwordCracked, .reachedDepth: power += 2
            default: break
            }
        }
        return Swift.min(10, power)
    }

    // MARK: - Hover

    /// The card in a holder of its size, so it can lift out of the row
    /// under the mouse without moving its neighbours.
    static func hoverSlot(_ face: Control) -> Control {
        let slot = Control()
        slot.customMinimumSize = BreachCardView.size
        slot.mouseFilter = .pass
        slot.addChild(node: face)
        face.setSize(BreachCardView.size)
        face.pivotOffsetRatio = Vector2(x: 0.5, y: 1)
        // The holder hears the mouse, not the card: a lifted card leaves
        // the holder under the mouse, so it never drops and lifts again.
        slot.mouseEntered.connect { lift(face, up: true) }
        slot.mouseExited.connect { lift(face, up: false) }
        return slot
    }

    static func lift(_ face: Control, up: Bool) {
        face.zIndex = up ? 2 : 0
        let tween = face.createTween().setParallel(true)
        _ = tween.tweenProperty(
            object: face, property: "position", finalVal: Vector2(x: 0, y: up ? -18 : 0).toVariant(), duration: 0.12
        ).setTrans(.back).setEase(.out)
        let scale: Float = up ? 1.05 : 1
        _ = tween.tweenProperty(
            object: face, property: "scale", finalVal: Vector2(x: scale, y: scale).toVariant(), duration: 0.12)
        let glow = up ? Color(r: 1.2, g: 1.25, b: 1.2, a: 1) : CrackAnimator.normal
        _ = tween.tweenProperty(object: face, property: "modulate", finalVal: glow.toVariant(), duration: 0.1)
    }

    // MARK: - The hit

    /// Flies a copy of the card from where it was to `target`, starting at
    /// `start`, and lands the hit there. Returns when it hits.
    static func strike(
        _ launch: Launch, target: Control?, tone: Tone, stage: CrackAnimator.Stage, at start: Double
    ) -> Double {
        let layer = stage.layer
        let ghost = BreachCardView.make(launch.model) {}
        ignoreMouse(ghost)
        layer.addChild(node: ghost)
        ghost.setSize(launch.rect.size)
        ghost.setGlobalPosition(launch.rect.position)
        ghost.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        let screenCentre = layer.getGlobalRect().getCenter()
        let point = target?.getGlobalRect().getCenter() ?? screenCentre
        let destination = point - launch.rect.size / 2
        let impact = start + windUp + flight
        let drop = tone == .drop

        let tween = ghost.createTween()
        _ = tween.tweenInterval(time: start)
        let charge = Color(r: 1.8, g: 1.8, b: 1.8, a: 1)
        _ = tween.tweenProperty(object: ghost, property: "modulate", finalVal: charge.toVariant(), duration: windUp)
        _ = tween.parallel().tweenProperty(
            object: ghost, property: "scale", finalVal: Vector2(x: 1.12, y: 1.12).toVariant(), duration: windUp
        ).setTrans(.quad).setEase(.out)
        _ = tween.tweenProperty(
            object: ghost, property: "position", finalVal: destination.toVariant(), duration: flight
        ).setTrans(.expo).setEase(.in)
        let small: Float = drop ? 0.45 : 0.25
        _ = tween.parallel().tweenProperty(
            object: ghost, property: "scale", finalVal: Vector2(x: small, y: small).toVariant(), duration: flight
        ).setTrans(.expo).setEase(.in)
        let tilt = point.x < launch.rect.getCenter().x ? -0.25 : 0.25
        _ = tween.parallel().tweenProperty(
            object: ghost, property: "rotation", finalVal: tilt.toVariant(), duration: flight)
        if !drop {
            _ = tween.tweenCallback(Callable({ () in freeze(ghost) }))
        }
        _ = tween.tweenProperty(
            object: ghost, property: "modulate", finalVal: CrackAnimator.clear.toVariant(), duration: 0.06)
        _ = tween.tweenCallback(Callable({ () in ghost.queueFree() }))
        guard !drop else { return impact }

        let power = Double(launch.power)
        shockwave(at: point, color: tone.color, layer: layer, at: impact, power: power)
        burst(launch.tokens, at: point, color: tone.color, layer: layer, at: impact)
        flash(tone.color, layer: layer, at: impact, strength: 0.06 + 0.012 * power)
        CrackAnimator.shake(stage, amplitude: 3 + 1.5 * power, at: impact, duration: 0.24)
        return impact
    }

    /// A ring that rings out from the point of impact, and a second, fainter.
    private static func shockwave(at point: Vector2, color: Color, layer: Control, at time: Double, power: Double) {
        for (delay, width, reach) in [(0.0, Int32(4), 2.2 + 0.15 * power), (0.06, Int32(2), 1.5 + 0.1 * power)] {
            let ring = Panel()
            let style = Phosphor.box(fill: Color(r: 0, g: 0, b: 0, a: 0), border: color, width: width)
            style.setCornerRadiusAll(radius: 60)
            style.antiAliasing = true
            ring.addThemeStyleboxOverride(name: "panel", stylebox: style)
            ring.setSize(Vector2(x: 120, y: 120))
            ring.setPosition(point - Vector2(x: 60, y: 60))
            ring.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
            ring.mouseFilter = .ignore
            ring.modulate = CrackAnimator.clear
            layer.addChild(node: ring)
            let tween = ring.createTween().setParallel(true)
            let start = time + delay
            _ = tween.tweenProperty(
                object: ring, property: "scale", finalVal: Vector2(x: Float(reach), y: Float(reach)).toVariant(),
                duration: 0.38
            ).from(value: Vector2(x: 0.15, y: 0.15).toVariant()).setTrans(.expo).setEase(.out).setDelay(start)
            _ = tween.tweenProperty(
                object: ring, property: "modulate", finalVal: CrackAnimator.clear.toVariant(), duration: 0.38
            ).from(value: Color(r: 1.6, g: 1.6, b: 1.6, a: 1).toVariant()).setDelay(start)
            _ = tween.chain().tweenCallback(Callable({ () in ring.queueFree() }))
        }
    }

    /// Scraps of code that fly off the point of impact.
    private static func burst(_ tokens: [String], at point: Vector2, color: Color, layer: Control, at time: Double) {
        for (index, token) in tokens.enumerated() {
            let label = Phosphor.label(token, color: color, size: 14)
            label.addThemeConstantOverride(name: "outline_size", constant: 4)
            label.addThemeColorOverride(name: "font_outline_color", color: Phosphor.background)
            label.mouseFilter = .ignore
            label.modulate = CrackAnimator.clear
            layer.addChild(node: label)
            let origin = point - Vector2(x: 24, y: 9)
            label.setPosition(origin)
            // Spread evenly round the circle, each a little off its spoke.
            let angle = Double(index) / Double(Swift.max(tokens.count, 1)) * 6.283 + Double(index % 3) * 0.21
            let reach = 80 + Double((index * 53) % 5) * 26
            let end = origin + Vector2(x: Float(cos(angle) * reach), y: Float(sin(angle) * reach * 0.7))
            let tween = label.createTween().setParallel(true)
            _ = tween.tweenProperty(object: label, property: "position", finalVal: end.toVariant(), duration: 0.5)
                .setTrans(.expo).setEase(.out).setDelay(time)
            _ = tween.tweenProperty(
                object: label, property: "modulate", finalVal: CrackAnimator.normal.toVariant(),
                duration: 0.03
            ).setDelay(time)
            _ = tween.tweenProperty(
                object: label, property: "modulate", finalVal: CrackAnimator.clear.toVariant(),
                duration: 0.25
            ).setDelay(time + 0.3)
            _ = tween.chain().tweenCallback(Callable({ () in label.queueFree() }))
        }
    }

    /// The whole screen lights for a blink, in the hit's color.
    private static func flash(_ color: Color, layer: Control, at time: Double, strength: Double) {
        let rect = ColorRect()
        rect.color = color
        rect.setAnchorsAndOffsetsPreset(.fullRect)
        rect.mouseFilter = .ignore
        rect.modulate = CrackAnimator.clear
        layer.addChild(node: rect)
        let tween = rect.createTween()
        _ = tween.tweenInterval(time: time)
        _ = tween.tweenProperty(
            object: rect, property: "modulate", finalVal: Color(r: 1, g: 1, b: 1, a: Float(strength)).toVariant(),
            duration: 0.02)
        _ = tween.tweenProperty(
            object: rect, property: "modulate", finalVal: CrackAnimator.clear.toVariant(), duration: 0.2)
        _ = tween.tweenCallback(Callable({ () in rect.queueFree() }))
    }

    /// Hit-stop: the whole game holds still for a moment as the card hits.
    private static func freeze(_ node: Node) {
        guard let tree = node.getTree() else { return }
        Engine.timeScale = 0.05
        let timer = tree.createTimer(
            timeSec: hitStop, processAlways: true, processInPhysics: false, ignoreTimeScale: true)
        timer.timeout.connect { Engine.timeScale = 1 }
    }

    /// Text that jumps out at `point` and drifts up: the result of a hit.
    static func pop(_ text: String, at point: Vector2, color: Color, size: Int32, layer: Control, at time: Double) {
        let label = Phosphor.label(text, color: color, size: size)
        label.addThemeConstantOverride(name: "outline_size", constant: 8)
        label.addThemeColorOverride(name: "font_outline_color", color: Phosphor.background)
        label.horizontalAlignment = .center
        label.mouseFilter = .ignore
        label.modulate = CrackAnimator.clear
        layer.addChild(node: label)
        label.setSize(Vector2(x: 360, y: Float(size) + 12))
        let origin = point - Vector2(x: 180, y: Float(size) / 2 + 6)
        label.setPosition(origin)
        label.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        let tween = label.createTween().setParallel(true)
        _ = tween.tweenProperty(
            object: label, property: "modulate", finalVal: CrackAnimator.normal.toVariant(),
            duration: 0.04
        ).setDelay(time)
        _ = tween.tweenProperty(
            object: label, property: "scale", finalVal: Vector2(x: 1, y: 1).toVariant(), duration: 0.22
        ).from(value: Vector2(x: 1.7, y: 1.7).toVariant()).setTrans(.back).setEase(.out).setDelay(time)
        _ = tween.tweenProperty(
            object: label, property: "position", finalVal: (origin - Vector2(x: 0, y: 34)).toVariant(),
            duration: 0.8
        ).setTrans(.quad).setEase(.out).setDelay(time)
        _ = tween.tweenProperty(
            object: label, property: "modulate", finalVal: CrackAnimator.clear.toVariant(),
            duration: 0.3
        ).setDelay(time + 0.6)
        _ = tween.chain().tweenCallback(Callable({ () in label.queueFree() }))
    }

    // MARK: - Refused

    /// A card that cannot run: it shakes its head, flushes red, and says
    /// why above itself, at once.
    static func refuse(_ face: Control, reason: String, layer: Control) {
        let tween = face.createTween()
        for offset in [12.0, -10, 8, -6, 3, 0] {
            _ = tween.tweenProperty(
                object: face, property: "position:x", finalVal: offset.toVariant(), duration: 0.035)
        }
        let red = face.createTween()
        _ = red.tweenProperty(
            object: face, property: "modulate", finalVal: CrackAnimator.normal.toVariant(), duration: 0.35
        ).from(value: Color(r: 2.2, g: 0.6, b: 0.55, a: 1).toVariant())
        let rect = face.getGlobalRect()
        pop(
            reason, at: Vector2(x: rect.getCenter().x, y: rect.position.y - 18), color: Phosphor.red, size: 18,
            layer: layer, at: 0)
    }

    private static func ignoreMouse(_ node: Node) {
        if let control = node as? Control { control.mouseFilter = .ignore }
        for child in node.getChildren() {
            if let child { ignoreMouse(child) }
        }
    }
}
