import SwiftGodot

/// The panels the ambient feed writes into (`AmbientFeed`): the player's
/// terminal, the server's log and the wire. Each is a fixed pool of labels
/// that the feed rewrites; a panel squeezed by the layout clips its oldest
/// lines instead of pushing the screen about.
enum AmbientView {
    struct Refs {
        let tty: [Label]
        let syslog: [Label]
        let outbound: Label
        let inbound: Label
        let spark: Label
        let stats: Label
        let hex: Label
        let ports: Label
    }

    /// The text size of the feeds: small and dim, behind the game.
    static let size: Int32 = 12
    static let lineHeight: Float = 15

    static func color(_ tone: AmbientText.Tone) -> Color {
        switch tone {
        case .dim: Phosphor.dim
        case .normal: Color(r: 0.16, g: 0.66, b: 0.28, a: 1)
        case .bright: Phosphor.bright
        case .amber: Phosphor.amber
        case .red: Phosphor.red
        }
    }

    /// A titled panel of `lines` labels, newest at the bottom, that takes
    /// the height it is given and clips the oldest lines.
    static func feed(title: String, lines: Int, minimumLines: Int) -> (panel: Control, labels: [Label]) {
        let column = Phosphor.vbox(separation: 2)
        column.addChild(node: Phosphor.label(title, color: Phosphor.green, size: size))
        // A rule under the title, for the lines to scroll up under.
        let rule = ColorRect()
        rule.color = Phosphor.dim
        rule.customMinimumSize = Vector2(x: 0, y: 1)
        rule.mouseFilter = .ignore
        column.addChild(node: rule)
        let clip = Control()
        clip.clipContents = true
        clip.sizeFlagsVertical = .expandFill
        clip.customMinimumSize = Vector2(x: 0, y: Float(minimumLines) * lineHeight)
        clip.mouseFilter = .ignore
        let box = Phosphor.vbox(separation: 0)
        var labels: [Label] = []
        for _ in 0..<lines {
            let label = line()
            labels.append(label)
            box.addChild(node: label)
        }
        clip.addChild(node: box)
        // Pinned to the bottom, growing up: a short panel loses the oldest.
        box.setAnchor(side: .left, anchor: 0)
        box.setAnchor(side: .right, anchor: 1)
        box.setAnchor(side: .top, anchor: 1)
        box.setAnchor(side: .bottom, anchor: 1)
        box.offsetLeft = 0
        box.offsetRight = 0
        box.offsetTop = -Double(lines) * Double(lineHeight)
        box.offsetBottom = 0
        box.growVertical = .begin
        column.addChild(node: clip)
        let panel = Phosphor.panel(column)
        panel.addThemeStyleboxOverride(
            name: "panel", stylebox: Phosphor.box(fill: Phosphor.background, border: Phosphor.dim, padding: 6))
        panel.sizeFlagsVertical = .expandFill
        return (panel, labels)
    }

    /// The wire between the player and the server: packets each way, the
    /// load, the bytes, the open ports.
    static func wire(_ refs: inout [Label]) -> Control {
        let column = Phosphor.vbox(separation: 1)
        column.addChild(node: Phosphor.label("NET", color: Phosphor.green, size: size))
        let colors = [Phosphor.green, color(.normal), Phosphor.dim, Phosphor.dim, Phosphor.dim, Phosphor.green]
        for tint in colors {
            let label = line()
            label.addThemeColorOverride(name: "font_color", color: tint)
            refs.append(label)
            column.addChild(node: label)
        }
        let panel = Phosphor.panel(column)
        panel.addThemeStyleboxOverride(
            name: "panel", stylebox: Phosphor.box(fill: Phosphor.background, border: Phosphor.dim, padding: 6))
        panel.sizeFlagsHorizontal = .expandFill
        return panel
    }

    /// The refs for a terminal, a log and a wire of six labels.
    static func refs(tty: [Label], syslog: [Label], wire: [Label]) -> Refs? {
        guard wire.count == 6 else { return nil }
        return Refs(
            tty: tty, syslog: syslog, outbound: wire[0], inbound: wire[1], spark: wire[2], stats: wire[3],
            hex: wire[4], ports: wire[5])
    }

    private static func line() -> Label {
        let label = Phosphor.label("", color: Phosphor.dim, size: size)
        label.clipText = true
        label.customMinimumSize = Vector2(x: 0, y: lineHeight)
        label.mouseFilter = .ignore
        return label
    }
}
