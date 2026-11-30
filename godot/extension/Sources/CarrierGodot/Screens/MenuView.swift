import CarrierCore
import SwiftGodot

/// The title screen: pick a mode (and a contract's objective), optionally
/// type a seed, and dial in. It holds no state: the root keeps the choice
/// and redraws the menu when it changes.
enum MenuView {
    /// The games the menu can start, as `--mode` names them.
    enum Mode: String, CaseIterable {
        case breach, regions, crack, contract

        var title: String {
            switch self {
            case .breach: "BREACH RUN"
            case .regions: "REGION BREACH"
            case .crack: "CRACK"
            case .contract: "CONTRACT"
            }
        }

        /// One or two short lines on what the mode is.
        var briefing: [String] {
            switch self {
            case .breach:
                ["A KIOSK, A CORPORATE HOST, THEN A SYSOP'S ROOT SERVER.", "PICK A PROGRAM AFTER EACH BREACH."]
            case .regions:
                ["THREE REGIONS: NETWORK, ACCOUNTS, SYSTEM.", "HOLD 2 OF 3 WHEN THE WINDOW CLOSES FOR ROOT."]
            case .crack:
                ["PLACE SYMBOL CARDS TO GUESS THE HIDDEN CODE.", "HIT: RIGHT SLOT. NEAR: WRONG SLOT. BEAT THE ALARM."]
            case .contract: ["TAKE A NETWORK NODE BY NODE.", "EACH NODE IS A CARD FIGHT."]
            }
        }
    }

    /// What the player has picked on the menu so far.
    struct Choice {
        var mode = Mode.breach
        var objectiveID = "takeover"
        var seedText = ""
        /// Why the typed seed was refused, until the player edits it.
        var seedError: String?
    }

    /// What the menu's buttons do. The root supplies them.
    struct Actions {
        var mode: (Mode) -> Void
        var objective: (String) -> Void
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
        column.customMinimumSize = Vector2(x: 820, y: 0)

        column.addChild(node: title())
        column.addChild(node: modes(content, choice: choice, actions: actions))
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

        let version = Phosphor.label("V\(CarrierVersion.current)  ESC PAUSES A GAME", color: Phosphor.dim, size: 12)
        version.horizontalAlignment = .right
        column.addChild(node: version)

        center.addChild(node: column)
        // Keyboard players start on DIAL IN.
        _ = dial.callDeferred(method: "grab_focus")
        return center
    }

    private static func title() -> Control {
        let box = Phosphor.vbox(separation: 2)
        box.addChild(node: Phosphor.label("NO CARRIER", color: Phosphor.bright, size: 72))
        box.addChild(node: Phosphor.label("A HACKING DECKBUILDER ON A GREEN SCREEN.", color: Phosphor.green, size: 18))
        box.addChild(node: Phosphor.label("ATDT 555-0199 ... CONNECT 2400", color: Phosphor.dim, size: 14))
        return box
    }

    private static func modes(_ content: ContentPack, choice: Choice, actions: Actions) -> Control {
        let box = Phosphor.vbox(separation: 10)
        box.addChild(node: Phosphor.label("MODE", color: Phosphor.bright))
        box.addChild(
            node: row(Mode.allCases.map { ($0.title, $0 == choice.mode, { [mode = $0] in actions.mode(mode) }) }))
        var lines = choice.mode.briefing
        if choice.mode == .contract {
            box.addChild(node: Phosphor.label("CONTRACT", color: Phosphor.bright))
            box.addChild(
                node: row(
                    content.objectives.map { objective in
                        (objective.name, objective.id == choice.objectiveID, { actions.objective(objective.id) })
                    }))
            lines = content.objective(choice.objectiveID)?.briefing ?? lines
        }
        let text = Phosphor.vbox(separation: 2)
        for line in lines { text.addChild(node: Phosphor.label("> " + line)) }
        box.addChild(node: text)
        return Phosphor.panel(box)
    }

    /// A row of buttons; the chosen one reads as pressed.
    private static func row(_ items: [(String, Bool, () -> Void)]) -> Control {
        let row = Phosphor.hbox(separation: 8)
        for (title, chosen, action) in items {
            let button = Phosphor.button(title, action: action)
            button.customMinimumSize = Vector2(x: 0, y: 40)
            if chosen {
                let pressed = Phosphor.box(fill: Phosphor.green, border: Phosphor.bright, width: 2)
                button.addThemeStyleboxOverride(name: "normal", stylebox: pressed)
                button.addThemeStyleboxOverride(name: "hover", stylebox: pressed)
                button.addThemeColorOverride(name: "font_color", color: Phosphor.background)
                button.addThemeColorOverride(name: "font_hover_color", color: Phosphor.background)
                button.addThemeColorOverride(name: "font_focus_color", color: Phosphor.background)
            }
            row.addChild(node: button)
        }
        return row
    }

    private static func seed(_ choice: Choice, actions: Actions) -> Control {
        let row = Phosphor.hbox(separation: 12)
        row.addChild(node: Phosphor.label("SEED", color: Phosphor.bright))
        let edit = LineEdit()
        edit.text = choice.seedText
        edit.placeholderText = "BLANK FOR A RANDOM ONE"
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
            ?? Phosphor.label("THE SAME SEED PLAYS THE SAME GAME.", color: Phosphor.dim, size: 12)
        return Phosphor.panel(Phosphor.vbox(separation: 4, [row, hint]))
    }

    private static func sized(_ button: Button) -> Button {
        button.customMinimumSize = Vector2(x: 150, y: 48)
        return button
    }
}
