import CarrierCore
import SwiftGodot

/// One card in hand: cost, name and type on top, the picture, then every
/// ability in words, and why it cannot run when it cannot.
enum CardView {
    /// The card with a flat button over the whole of it, for the click and
    /// the hover border (the gallery's cards; the hand in a fight is
    /// `HandLayer`, which moves faces by hand).
    static func make(_ card: CardDefinition, refusal: RejectReason?, play: @escaping () -> Void) -> Control {
        let holder = face(card, refusal: refusal)
        holder.tooltipText = card.abilities.map(\.long).joined(separator: "\n")
        let button = Button()
        button.flat = true
        button.mouseDefaultCursorShape = .pointingHand
        button.addThemeStyleboxOverride(name: "normal", stylebox: StyleBoxEmpty())
        button.addThemeStyleboxOverride(name: "pressed", stylebox: StyleBoxEmpty())
        let hover = Phosphor.box(fill: Color(r: 0, g: 0, b: 0, a: 0), border: Phosphor.bright, width: 3)
        hover.setExpandMarginAll(size: 8)
        button.addThemeStyleboxOverride(name: "hover", stylebox: hover)
        button.pressed.connect(play)
        holder.addChild(node: button)
        return holder
    }

    /// The picture's size on a contract card.
    static var artSize: Vector2 { Vector2(x: 184, y: 110) }

    /// The face alone: a panel that grows to fit its text. An `arriving`
    /// card decrypts its picture with glyph rain; `seed` varies the rain.
    static func face(
        _ card: CardDefinition, refusal: RejectReason?, arriving: Bool = false, seed: Int = 0
    ) -> PanelContainer {
        let playable = refusal == nil
        let holder = PanelContainer()
        holder.customMinimumSize = BattleView.cardSize
        let border = playable ? Phosphor.green : Phosphor.dim
        holder.addThemeStyleboxOverride(
            name: "panel", stylebox: Phosphor.box(fill: Phosphor.panel, border: border, width: 2, padding: 8))

        let column = Phosphor.vbox(separation: 4)
        let top = Phosphor.hbox(separation: 8)
        let cost = Phosphor.label(card.cost.label, color: Phosphor.background, size: 18)
        cost.horizontalAlignment = .center
        cost.customMinimumSize = Vector2(x: 26, y: 26)
        cost.addThemeStyleboxOverride(
            name: "normal",
            stylebox: Phosphor.box(fill: playable ? Phosphor.bright : Phosphor.dim, border: Phosphor.bright, padding: 1)
        )
        top.addChild(node: cost)
        let name = Phosphor.label(card.name, color: playable ? Phosphor.bright : Phosphor.green)
        name.clipText = true
        name.sizeFlagsHorizontal = .expandFill
        top.addChild(node: name)
        column.addChild(node: top)
        column.addChild(node: Phosphor.label(card.type.label + tags(card), color: Phosphor.dim, size: 12))
        column.addChild(
            node: CardArtView.make(
                cardID: card.id, size: artSize, arriving: arriving, dimmed: !playable, seed: seed))

        let headline = Phosphor.label(card.headline, color: Phosphor.bright, size: 18)
        headline.autowrapMode = .wordSmart
        column.addChild(node: headline)
        for ability in card.abilities {
            let line = Phosphor.label(ability.long, size: 12)
            line.autowrapMode = .wordSmart
            column.addChild(node: line)
        }
        column.addChild(node: Phosphor.spacer())
        if let refusal {
            column.addChild(node: Phosphor.label(refusal.shortLabel, color: Phosphor.red, size: 14))
        }
        holder.addChild(node: column)
        return holder
    }

    /// The back of a card, for one that crosses between the piles.
    /// `caption` writes the name on it, for a back seen at full size.
    static func back(size: Vector2, caption: Bool = true) -> PanelContainer {
        let holder = PanelContainer()
        holder.customMinimumSize = size
        holder.addThemeStyleboxOverride(
            name: "panel", stylebox: Phosphor.box(fill: Phosphor.panel, border: Phosphor.green, width: 6, padding: 14))
        let inner = PanelContainer()
        inner.addThemeStyleboxOverride(
            name: "panel", stylebox: Phosphor.box(fill: Phosphor.background, border: Phosphor.dim, width: 4))
        let center = CenterContainer()
        if caption { center.addChild(node: Phosphor.label("NO\nCARRIER", color: Phosphor.dim, size: 22)) }
        inner.addChild(node: center)
        holder.addChild(node: inner)
        return holder
    }

    private static func tags(_ card: CardDefinition) -> String {
        card.tags.isEmpty ? "" : "  " + card.tags.map(\.label).joined(separator: " ")
    }
}
