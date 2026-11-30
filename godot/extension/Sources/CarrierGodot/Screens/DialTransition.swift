import SwiftGodot

/// The move between the two halves of the game (decisions.md, "The
/// transition"). Dialling in: the planning desk zooms into the node you
/// picked and goes dark, a modem dials on a black phosphor screen, and the
/// CRT powers on into the battle. Hanging up: NO CARRIER over the battle,
/// the monitor collapses to a line and a dot, and the desk comes back out of
/// the dark. Both take the clicks while they run.
enum DialTransition {
    /// Runs the dial-in over `host`. `screen` is the desk now showing;
    /// `swap` draws the battle and returns its screen; `done` runs at the
    /// end.
    static func dialIn(
        on host: Control, screen: Control, toward point: Vector2, lines: [String],
        swap: @escaping () -> Control?, done: @escaping () -> Void
    ) {
        let overlay = makeOverlay(on: host)
        let veil = overlay.veil
        let text = Phosphor.label("", color: Phosphor.bright, size: 30)
        text.horizontalAlignment = .left
        text.customMinimumSize = Vector2(x: 620, y: 140)
        let middle = CenterContainer()
        middle.setAnchorsAndOffsetsPreset(.fullRect)
        middle.mouseFilter = .ignore
        middle.addChild(node: text)
        overlay.root.addChild(node: middle)

        screen.pivotOffset = point
        let tween = host.createTween()
        _ = tween.tweenProperty(
            object: screen, property: "scale", finalVal: Vector2(x: 2.6, y: 2.6).toVariant(), duration: 0.8
        ).setTrans(.cubic).setEase(.in)
        _ = tween.parallel().tweenProperty(
            object: veil, property: "color", finalVal: Color(r: 0, g: 0, b: 0, a: 1).toVariant(), duration: 0.8
        ).setTrans(.cubic).setEase(.in)
        var shown: [String] = []
        for line in lines {
            _ = tween.tweenInterval(time: 0.45)
            _ = tween.tweenCallback(
                Callable({ () in
                    shown.append(line)
                    text.text = shown.joined(separator: "\n")
                }))
        }
        _ = tween.tweenInterval(time: 0.6)
        _ = tween.tweenCallback(
            Callable({ () in
                text.text = ""
                if let battle = swap() { battle.modulate = Color(r: 1, g: 1, b: 1, a: 1) }
                host.moveChild(childNode: overlay.root, toIndex: -1)
                powerOn(overlay: overlay, host: host, done: done)
            }))
    }

    /// Runs the hang-up over `host`: `screen` is the battle now showing,
    /// `swap` draws the desk and returns its screen.
    static func hangUp(
        on host: Control, screen: Control, swap: @escaping () -> Control?, done: @escaping () -> Void
    ) {
        let overlay = makeOverlay(on: host)
        let words = Phosphor.label("NO CARRIER", color: Phosphor.bright, size: 84)
        words.setAnchorsAndOffsetsPreset(.center)
        words.growHorizontal = .both
        words.growVertical = .both
        words.horizontalAlignment = .center
        words.modulate = Color(r: 1, g: 1, b: 1, a: 0)
        overlay.root.addChild(node: words)

        let size = host.getSize()
        screen.pivotOffset = size / 2
        let tween = host.createTween()
        _ = tween.tweenProperty(
            object: overlay.veil, property: "color", finalVal: Color(r: 0, g: 0, b: 0, a: 0.6).toVariant(),
            duration: 0.15)
        _ = tween.parallel().tweenProperty(
            object: words, property: "modulate", finalVal: Color(r: 1, g: 1, b: 1, a: 1).toVariant(), duration: 0.15)
        _ = tween.tweenInterval(time: 1.0)
        // The monitor switches off: the picture folds to a line, then a dot.
        _ = tween.tweenProperty(
            object: words, property: "modulate", finalVal: Color(r: 1, g: 1, b: 1, a: 0).toVariant(), duration: 0.2)
        _ = tween.parallel().tweenProperty(
            object: screen, property: "scale", finalVal: Vector2(x: 1, y: 0.004).toVariant(), duration: 0.22
        ).setTrans(.quad).setEase(.in)
        _ = tween.parallel().tweenProperty(
            object: overlay.veil, property: "color", finalVal: Color(r: 0, g: 0, b: 0, a: 0.85).toVariant(),
            duration: 0.22)
        _ = tween.tweenProperty(
            object: screen, property: "scale", finalVal: Vector2(x: 0.002, y: 0.004).toVariant(), duration: 0.16
        ).setTrans(.quad).setEase(.in)
        _ = tween.parallel().tweenProperty(
            object: overlay.veil, property: "color", finalVal: Color(r: 0, g: 0, b: 0, a: 1).toVariant(),
            duration: 0.16)
        _ = tween.tweenInterval(time: 0.35)
        _ = tween.tweenCallback(
            Callable({ () in
                guard let desk = swap() else {
                    overlay.root.queueFree()
                    done()
                    return
                }
                host.moveChild(childNode: overlay.root, toIndex: -1)
                desk.pivotOffset = size / 2
                desk.scale = Vector2(x: 1.25, y: 1.25)
                let back = host.createTween().setParallel(true)
                _ = back.tweenProperty(
                    object: desk, property: "scale", finalVal: Vector2(x: 1, y: 1).toVariant(), duration: 1.1
                ).setTrans(.cubic).setEase(.out)
                _ = back.tweenProperty(
                    object: overlay.veil, property: "color", finalVal: Color(r: 0, g: 0, b: 0, a: 0).toVariant(),
                    duration: 1.1
                ).setTrans(.cubic).setEase(.out)
                _ = back.chain().tweenCallback(
                    Callable({ () in
                        overlay.root.queueFree()
                        done()
                    }))
            }))
    }

    // MARK: - Parts

    private struct Overlay {
        let root: Control
        let veil: ColorRect
    }

    /// A full-window layer above the screen that takes every click, with a
    /// black veil that starts clear.
    private static func makeOverlay(on host: Control) -> Overlay {
        let root = Control()
        root.setAnchorsAndOffsetsPreset(.fullRect)
        root.mouseFilter = .stop
        let veil = ColorRect()
        veil.color = Color(r: 0, g: 0, b: 0, a: 0)
        veil.setAnchorsAndOffsetsPreset(.fullRect)
        veil.mouseFilter = .ignore
        root.addChild(node: veil)
        host.addChild(node: root)
        return Overlay(root: root, veil: veil)
    }

    /// The CRT warming up: a bright line across the black that opens into
    /// the whole picture, then the black lifts.
    private static func powerOn(overlay: Overlay, host: Control, done: @escaping () -> Void) {
        let size = host.getSize()
        let line = ColorRect()
        line.color = Phosphor.bright
        line.mouseFilter = .ignore
        line.setPosition(Vector2(x: 0, y: size.y / 2 - 2))
        line.setSize(Vector2(x: size.x, y: 4))
        line.pivotOffset = Vector2(x: size.x / 2, y: 2)
        line.scale = Vector2(x: 0.02, y: 1)
        overlay.root.addChild(node: line)
        let tween = host.createTween()
        _ = tween.tweenProperty(
            object: line, property: "scale", finalVal: Vector2(x: 1, y: 1).toVariant(), duration: 0.18
        ).setTrans(.quad).setEase(.out)
        _ = tween.tweenProperty(
            object: line, property: "scale", finalVal: Vector2(x: 1, y: size.y / 4).toVariant(), duration: 0.22
        ).setTrans(.quad).setEase(.in)
        _ = tween.parallel().tweenProperty(
            object: line, property: "color", finalVal: Color(r: 0.45, g: 1, b: 0.55, a: 0).toVariant(), duration: 0.22)
        _ = tween.parallel().tweenProperty(
            object: overlay.veil, property: "color", finalVal: Color(r: 0, g: 0, b: 0, a: 0).toVariant(),
            duration: 0.35)
        _ = tween.tweenCallback(
            Callable({ () in
                overlay.root.queueFree()
                done()
            }))
    }
}
