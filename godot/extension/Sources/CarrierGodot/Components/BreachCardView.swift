import CarrierCore
import SwiftGodot

/// One program: its cost and its noise, its name, its picture, what it
/// needs and gives, and why it cannot run now. A program that depends on something not yet
/// known says so: it is a gamble.
enum BreachCardView {
    static var size: Vector2 { size(compact: false) }
    /// A region breach card is compact: its rules are a line or two, and
    /// the region board leaves less room for the hand.
    static func size(compact: Bool) -> Vector2 { Vector2(x: 168, y: compact ? 214 : 262) }
    /// The picture's size: the card's width less its margins, and a little
    /// wider than the pictures, which are cropped top and bottom to fit.
    static func artSize(compact: Bool) -> Vector2 { Vector2(x: 152, y: compact ? 56 : 80) }

    struct Model {
        var card: BreachCard
        var rules: String
        var refusal: String?
        /// Properties it depends on that are not yet known.
        var gamble: [String] = []
        /// Whether noise counts here: without it, LOUD and QUIET mean
        /// nothing and are not shown.
        var showNoise = true
        /// Region breach: the card's power, shown as a badge.
        var power: Int?
        /// A region breach card: smaller, with a shorter picture.
        var compact = false
    }

    /// An `arriving` card decrypts its picture with glyph rain; `seed`
    /// varies the rain.
    static func make(
        _ model: Model, arriving: Bool = false, seed: Int = 0, click: @escaping () -> Void
    ) -> Control {
        let card = model.card
        let usable = model.refusal == nil
        let button = Button()
        button.customMinimumSize = size(compact: model.compact)
        button.mouseDefaultCursorShape = .pointingHand
        let border = usable ? Phosphor.green : Phosphor.dim
        button.addThemeStyleboxOverride(
            name: "normal", stylebox: Phosphor.box(fill: Phosphor.panel, border: border, width: 2))
        // Under the mouse: a brighter border and a soft phosphor glow round it.
        let glow = usable ? Phosphor.bright : Phosphor.red
        let hover = Phosphor.box(
            fill: Phosphor.panel, border: Phosphor.bright, width: 3)
        hover.shadowColor = Color(r: glow.red, g: glow.green, b: glow.blue, a: usable ? 0.45 : 0.3)
        hover.shadowSize = 14
        button.addThemeStyleboxOverride(name: "hover", stylebox: hover)
        button.pressed.connect(click)

        let margin = MarginContainer()
        margin.setAnchorsAndOffsetsPreset(.fullRect)
        for side in ["left", "right", "top", "bottom"] {
            margin.addThemeConstantOverride(name: StringName("margin_\(side)"), constant: 8)
        }
        margin.mouseFilter = .pass
        let face = Phosphor.vbox(separation: 5)
        face.mouseFilter = .pass
        let top = Phosphor.hbox(separation: 6)
        top.mouseFilter = .pass
        top.addChild(node: badge("\(card.cost)", fill: usable ? Phosphor.bright : Phosphor.dim))
        top.addChild(node: Phosphor.spacer())
        if let power = model.power {
            let value = Phosphor.label("\(power)", color: Phosphor.bright, size: 26)
            value.tooltipText = "POWER"
            top.addChild(node: value)
        }
        if !model.showNoise {
            // No noise on this server: nothing to say.
        } else if card.loud > 0 {
            top.addChild(node: badge("LOUD \(card.loud)", fill: Phosphor.red))
        } else {
            top.addChild(node: Phosphor.label("QUIET", color: Phosphor.green, size: 12))
        }
        face.addChild(node: top)
        let name = Phosphor.label(card.name, color: usable ? Phosphor.bright : Phosphor.green, size: 18)
        name.autowrapMode = .wordSmart
        face.addChild(node: name)
        let art = CardArtView.make(
            cardID: card.id, deck: .breach, size: artSize(compact: model.compact), arriving: arriving,
            dimmed: !usable, seed: seed)
        if let refusal = model.refusal, model.compact {
            // A compact card has no room under its rules: the refusal goes
            // over its picture, which is dimmed.
            face.addChild(node: overlaid(art, with: refusal))
        } else {
            face.addChild(node: art)
        }
        let rules = Phosphor.label(model.rules, size: 13)
        rules.autowrapMode = .wordSmart
        face.addChild(node: rules)
        let spacer = Phosphor.spacer()
        spacer.mouseFilter = .pass
        face.addChild(node: spacer)
        if let refusal = model.refusal, !model.compact {
            let line = Phosphor.label(refusal, color: Phosphor.red, size: 12)
            line.autowrapMode = .wordSmart
            face.addChild(node: line)
        } else if !model.gamble.isEmpty && model.refusal == nil {
            let line = Phosphor.label(
                "GAMBLE: ? " + model.gamble.joined(separator: ", "), color: Phosphor.amber, size: 12)
            line.autowrapMode = .wordSmart
            face.addChild(node: line)
        }
        margin.addChild(node: face)
        button.addChild(node: margin)
        return button
    }

    /// A picture with a line of red text across its middle.
    private static func overlaid(_ art: Control, with text: String) -> Control {
        let stack = MarginContainer()
        stack.mouseFilter = .pass
        stack.addChild(node: art)
        let line = Phosphor.label(text, color: Phosphor.red, size: 13)
        line.horizontalAlignment = .center
        line.verticalAlignment = .center
        line.autowrapMode = .wordSmart
        line.addThemeConstantOverride(name: "outline_size", constant: 6)
        line.addThemeColorOverride(name: "font_outline_color", color: Phosphor.background)
        stack.addChild(node: line)
        return stack
    }

    private static func badge(_ text: String, fill: Color) -> Label {
        let label = Phosphor.label(text, color: Phosphor.background, size: 14)
        label.horizontalAlignment = .center
        label.customMinimumSize = Vector2(x: 24, y: 22)
        label.addThemeStyleboxOverride(name: "normal", stylebox: Phosphor.box(fill: fill, border: fill, padding: 2))
        return label
    }
}
