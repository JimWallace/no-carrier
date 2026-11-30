import CarrierCore
import SwiftGodot

/// The title screen: pick a contract, optionally type a seed, and dial in.
/// It holds no state: the root keeps the choice and redraws the menu when
/// it changes.
enum MenuView {
    /// What the player has picked on the menu so far.
    struct Choice {
        var objectiveID: String
        var seedText = ""
        /// Why the typed seed was refused, until the player edits it.
        var seedError: String?
    }

    /// What the menu's buttons do. The root supplies them.
    struct Actions {
        var pick: (String) -> Void
        var seedChanged: (String) -> Void
        var dial: () -> Void
        var help: () -> Void
        var quit: () -> Void
    }

    static func make(_ content: ContentPack, choice: Choice, actions: Actions) -> Control {
        let center = CenterContainer()
        center.sizeFlagsHorizontal = .expandFill
        center.sizeFlagsVertical = .expandFill
        let column = Phosphor.vbox(separation: 18)
        column.customMinimumSize = Vector2(x: 760, y: 0)

        column.addChild(node: title())
        column.addChild(node: contracts(content, choice: choice, pick: actions.pick))
        column.addChild(node: seed(choice, actions: actions))

        let buttons = Phosphor.hbox(separation: 12)
        let dial = Phosphor.button("DIAL IN", action: actions.dial)
        dial.customMinimumSize = Vector2(x: 220, y: 48)
        dial.addThemeFontSizeOverride(name: "font_size", fontSize: 22)
        buttons.addChild(node: dial)
        buttons.addChild(node: Phosphor.spacer())
        buttons.addChild(node: sized(Phosphor.button("HOW TO PLAY", action: actions.help)))
        buttons.addChild(node: sized(Phosphor.button("QUIT", action: actions.quit)))
        column.addChild(node: buttons)

        let version = Phosphor.label("V\(CarrierVersion.current)  ESC: BACK", color: Phosphor.dim, size: 12)
        version.horizontalAlignment = .right
        column.addChild(node: version)

        center.addChild(node: column)
        // Keyboard players start on DIAL IN.
        _ = dial.callDeferred(method: "grab_focus")
        return center
    }

    private static func title() -> Control {
        let box = Phosphor.vbox(separation: 2)
        let name = Phosphor.label("NO CARRIER", color: Phosphor.bright, size: 72)
        box.addChild(node: name)
        box.addChild(node: Phosphor.label("A HACKING DECKBUILDER ON A GREEN SCREEN.", color: Phosphor.green, size: 18))
        box.addChild(node: Phosphor.label("ATDT 555-0199 ... CONNECT 2400", color: Phosphor.dim, size: 14))
        return box
    }

    private static func contracts(
        _ content: ContentPack, choice: Choice, pick: @escaping (String) -> Void
    )
        -> Control
    {
        let box = Phosphor.vbox(separation: 10)
        box.addChild(node: Phosphor.label("CONTRACT", color: Phosphor.bright))
        let row = Phosphor.hbox(separation: 8)
        for objective in content.objectives {
            let id = objective.id
            let button = Phosphor.button(objective.name) { pick(id) }
            button.customMinimumSize = Vector2(x: 0, y: 40)
            if id == choice.objectiveID {
                // The chosen contract reads as pressed.
                button.addThemeStyleboxOverride(
                    name: "normal", stylebox: Phosphor.box(fill: Phosphor.green, border: Phosphor.bright, width: 2))
                button.addThemeStyleboxOverride(
                    name: "hover", stylebox: Phosphor.box(fill: Phosphor.green, border: Phosphor.bright, width: 2))
                button.addThemeColorOverride(name: "font_color", color: Phosphor.background)
                button.addThemeColorOverride(name: "font_hover_color", color: Phosphor.background)
            }
            row.addChild(node: button)
        }
        box.addChild(node: row)
        if let objective = content.objective(choice.objectiveID) {
            let lines = Phosphor.vbox(separation: 2)
            for line in objective.briefing { lines.addChild(node: Phosphor.label("> " + line)) }
            box.addChild(node: lines)
        }
        return Phosphor.panel(box)
    }

    private static func seed(_ choice: Choice, actions: Actions) -> Control {
        let row = Phosphor.hbox(separation: 12)
        row.addChild(node: Phosphor.label("SEED", color: Phosphor.bright))
        let edit = LineEdit()
        edit.text = choice.seedText
        edit.placeholderText = "BLANK FOR A RANDOM NETWORK"
        edit.sizeFlagsHorizontal = .expandFill
        edit.addThemeStyleboxOverride(
            name: "normal", stylebox: Phosphor.box(fill: Phosphor.background, border: Phosphor.dim))
        edit.addThemeStyleboxOverride(
            name: "focus", stylebox: Phosphor.box(fill: Phosphor.background, border: Phosphor.bright))
        edit.addThemeColorOverride(name: "font_color", color: Phosphor.bright)
        edit.addThemeColorOverride(name: "font_placeholder_color", color: Phosphor.dim)
        edit.addThemeColorOverride(name: "caret_color", color: Phosphor.bright)
        edit.textChanged.connect { actions.seedChanged($0) }
        edit.textSubmitted.connect { _ in actions.dial() }
        row.addChild(node: edit)
        let hint =
            choice.seedError.map { Phosphor.label($0, color: Phosphor.red, size: 12) }
            ?? Phosphor.label("THE SAME SEED GIVES THE SAME NETWORK.", color: Phosphor.dim, size: 12)
        let box = Phosphor.vbox(separation: 4, [row, hint])
        return Phosphor.panel(box)
    }

    private static func sized(_ button: Button) -> Button {
        button.customMinimumSize = Vector2(x: 150, y: 48)
        return button
    }
}
