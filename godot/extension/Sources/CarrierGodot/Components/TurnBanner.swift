import SwiftGodot

/// The card that comes up when you end a turn: the turn that ended, what
/// the ICE did, and the turn that starts. `NoCarrierGame` fades it in and
/// out over the battle, so the end of a turn reads as a moment and not as a
/// redraw.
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

    static func shownLines(_ lines: [String]) -> [String] {
        guard lines.count > maxLines, let last = lines.last else { return lines }
        return Array(lines.prefix(maxLines - 1)) + [last]
    }

    private static func centered(_ label: Label) -> Label {
        label.horizontalAlignment = .center
        return label
    }
}
