import SwiftGodot

/// The card that comes up when you end a turn: the turn that ended, what
/// the ICE did, and the turn that starts. `NoCarrierGame` fades it in and
/// out over the battle, so the end of a turn reads as a moment and not as a
/// redraw. The battle uses it; the breach plays its turn end in
/// `BreachTimeline` with the rest of its events.
enum TurnBanner {
    /// The most lines the banner shows. On a longer turn it keeps the first
    /// ones, where the ICE moves are, and the last one, the next draw.
    static let maxLines = 8

    /// `took` is the Integrity the ICE took this turn; the border turns red
    /// when it is more than zero.
    static func make(ended turn: Int, lines: [String], took: Int) -> Control {
        let hurt = took > 0
        let box = Phosphor.vbox(separation: 6)
        box.customMinimumSize = Vector2(x: 560, y: 0)
        let title = Phosphor.label("END OF TURN \(turn)", color: Phosphor.amber, size: 30)
        title.horizontalAlignment = .center
        box.addChild(node: title)
        let shown = shownLines(lines)
        if shown.isEmpty {
            box.addChild(node: centered(Phosphor.label("THE ICE DID NOTHING", color: Phosphor.dim)))
        }
        for line in shown {
            box.addChild(node: centered(Phosphor.label(line, color: Phosphor.green, size: 18)))
        }
        if hurt {
            box.addChild(node: centered(Phosphor.label("INTEGRITY -\(took)", color: Phosphor.red, size: 22)))
        }
        let panel = PanelContainer()
        panel.addThemeStyleboxOverride(
            name: "panel",
            stylebox: Phosphor.box(
                fill: Phosphor.background, border: hurt ? Phosphor.red : Phosphor.amber, width: 3, padding: 18))
        panel.addChild(node: box)
        return panel
    }

    /// Flashes `parent` and shows `card` over it: it fades in, holds and
    /// fades out, then frees itself. While it holds it takes the clicks, so
    /// a double click on END TURN does not end the next turn too. A banner
    /// still showing from the turn before goes at once.
    static func present(_ card: Control, hurt: Bool, over parent: Control) {
        if let old = parent.getNodeOrNull(path: NodePath(name)) {
            parent.removeChild(node: old)
            old.queueFree()
        }
        let holder = Control()
        holder.name = StringName(name)
        holder.setAnchorsAndOffsetsPreset(.fullRect)
        holder.mouseFilter = .stop
        let veil = ColorRect()
        veil.color = Color(r: 0, g: 0, b: 0, a: 0.45)
        let flash = ColorRect()
        var tint = hurt ? Phosphor.red : Phosphor.bright
        tint.alpha = hurt ? 0.35 : 0.18
        flash.color = tint
        let center = CenterContainer()
        center.addChild(node: card)
        for layer in [veil, flash, center] as [Control] {
            layer.setAnchorsAndOffsetsPreset(.fullRect)
            layer.mouseFilter = .ignore
            holder.addChild(node: layer)
        }
        holder.modulate = Color(r: 1, g: 1, b: 1, a: 0)
        parent.addChild(node: holder)

        _ = flash.createTween().tweenProperty(
            object: flash, property: "color:a", finalVal: Variant(0.0), duration: 0.45)
        let tween = holder.createTween()
        _ = tween.tweenProperty(object: holder, property: "modulate:a", finalVal: Variant(1.0), duration: 0.12)
        _ = tween.tweenInterval(time: 1.1)
        _ = tween.tweenCallback(Callable { [weak holder] in holder?.mouseFilter = .ignore })
        _ = tween.tweenProperty(object: holder, property: "modulate:a", finalVal: Variant(0.0), duration: 0.45)
        _ = tween.tweenCallback(Callable { [weak holder] in holder?.queueFree() })
    }

    /// The node name of a banner that shows, so the next one can replace it.
    private static let name = "TurnBanner"

    static func shownLines(_ lines: [String]) -> [String] {
        guard lines.count > maxLines, let last = lines.last else { return lines }
        return Array(lines.prefix(maxLines - 1)) + [last]
    }

    private static func centered(_ label: Label) -> Label {
        label.horizontalAlignment = .center
        return label
    }
}
