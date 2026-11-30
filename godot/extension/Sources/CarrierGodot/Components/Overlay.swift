import CarrierCore
import SwiftGodot

/// The choice screens that sit over the map or a battle: GHOST or CLAIM,
/// the loot, a DATA upgrade, and the end of the contract.
enum Overlay {
    /// `page` with `dialog` centered over it on a dark veil.
    static func over(_ page: Control, _ dialog: Control) -> Control {
        let holder = Control()
        holder.sizeFlagsHorizontal = .expandFill
        holder.sizeFlagsVertical = .expandFill
        page.setAnchorsAndOffsetsPreset(.fullRect)
        holder.addChild(node: page)
        let veil = ColorRect()
        veil.color = Color(r: 0, g: 0, b: 0, a: 0.72)
        veil.setAnchorsAndOffsetsPreset(.fullRect)
        holder.addChild(node: veil)
        let center = CenterContainer()
        center.setAnchorsAndOffsetsPreset(.fullRect)
        center.addChild(node: Phosphor.panel(dialog))
        holder.addChild(node: center)
        return holder
    }

    static func accessChoice(node: Int, send: @escaping (ContractAction) -> Void) -> Control {
        let box = Phosphor.vbox(separation: 12)
        box.addChild(node: Phosphor.label("AUTH BREACHED ON NODE \(node)", color: Phosphor.bright, size: 24))
        box.addChild(
            node: Phosphor.hbox(
                separation: 16,
                [
                    choice("P0WN IT", "FIGHT ON THROUGH THE KERNEL.\nCAPTURE THE NODE AND TAKE LOOT.") { send(.claim) },
                    choice("GHOST IT", "LEAVE NOW WITH ACCESS.\nQUIET: THE SYSOP NOTICES LESS.") { send(.ghost) },
                ]))
        return box
    }

    /// The loot. With Storage full, taking a card means deleting one, so
    /// `pick` gets the choice and the root asks which card goes.
    static func reward(
        _ session: ContractSession, choices: [String], pick: @escaping (Int) -> Void, skip: @escaping () -> Void
    ) -> Control {
        let box = Phosphor.vbox(separation: 12)
        box.addChild(node: Phosphor.label("LOOT: TAKE ONE CARD", color: Phosphor.bright, size: 24))
        let state = session.state
        if state.deck.count >= state.storage {
            box.addChild(
                node: Phosphor.label(
                    "STORAGE FULL (\(state.deck.count)/\(state.storage)). TAKING ONE DELETES ONE.",
                    color: Phosphor.amber))
        }
        let cards = Phosphor.hbox(separation: 12)
        for (index, id) in choices.enumerated() {
            guard let card = session.content.card(id) else { continue }
            cards.addChild(node: CardView.make(card, refusal: nil) { pick(index) })
        }
        box.addChild(node: cards)
        box.addChild(node: Phosphor.button("SKIP", action: skip))
        return box
    }

    /// Storage is full: which deck card to delete for the loot.
    static func replace(
        _ session: ContractSession, taking cardID: String, delete: @escaping (Int) -> Void,
        cancel: @escaping () -> Void
    ) -> Control {
        let box = Phosphor.vbox(separation: 8)
        let name = session.content.card(cardID)?.name ?? cardID.uppercased()
        box.addChild(
            node: Phosphor.label("STORAGE FULL. DELETE ONE CARD FOR \(name)", color: Phosphor.bright, size: 22))
        let grid = GridContainer()
        grid.columns = 3
        grid.addThemeConstantOverride(name: "h_separation", constant: 8)
        grid.addThemeConstantOverride(name: "v_separation", constant: 8)
        for (index, id) in session.state.deck.enumerated() {
            let card = session.content.card(id)
            let label = "\(card?.name ?? id.uppercased())  \(card?.headline ?? "")"
            let button = Phosphor.button(label) { delete(index) }
            button.customMinimumSize = Vector2(x: 260, y: 0)
            button.alignment = .left
            grid.addChild(node: button)
        }
        box.addChild(node: grid)
        box.addChild(node: Phosphor.button("BACK", action: cancel))
        return box
    }

    static func upgrade(_ choices: [RigUpgrade], send: @escaping (ContractAction) -> Void) -> Control {
        let box = Phosphor.vbox(separation: 12)
        box.addChild(node: Phosphor.label("DATA: CHOOSE AN UPGRADE", color: Phosphor.bright, size: 24))
        for (index, upgrade) in choices.enumerated() {
            box.addChild(node: Phosphor.button(upgrade.label) { send(.chooseUpgrade(choice: index)) })
        }
        return box
    }

    /// What the end-of-contract dialog's buttons do.
    struct EndActions {
        var again: () -> Void
        var retry: () -> Void
        var menu: () -> Void
    }

    static func ended(_ session: ContractSession, outcome: ContractOutcome, actions: EndActions) -> Control {
        let box = Phosphor.vbox(separation: 12)
        let title = outcome.title(win: session.state.objective.win)
        box.addChild(node: Phosphor.label(title, color: outcome == .won ? Phosphor.bright : Phosphor.red, size: 32))
        if let payout = session.state.payout { box.addChild(node: Phosphor.label("PAYOUT: \(payout.label)")) }
        box.addChild(
            node: Phosphor.label(
                "\(session.state.objective.name)  TICK \(session.state.tick)  SEED \(Seed.display(session.state.seed))",
                color: Phosphor.dim))
        box.addChild(
            node: Phosphor.hbox(
                separation: 8,
                [
                    Phosphor.button("NEW CONTRACT", action: actions.again),
                    Phosphor.button("SAME SEED AGAIN", action: actions.retry),
                    Phosphor.button("MAIN MENU", action: actions.menu),
                ]))
        return box
    }

    /// ESC during a contract.
    static func paused(
        resume: @escaping () -> Void, help: @escaping () -> Void, menu: @escaping () -> Void
    )
        -> Control
    {
        let box = Phosphor.vbox(separation: 10)
        box.customMinimumSize = Vector2(x: 320, y: 0)
        box.addChild(node: Phosphor.label("PAUSED", color: Phosphor.bright, size: 28))
        for (title, action) in [("RESUME", resume), ("HOW TO PLAY", help), ("HANG UP: MAIN MENU", menu)] {
            let button = Phosphor.button(title, action: action)
            button.customMinimumSize = Vector2(x: 0, y: 40)
            box.addChild(node: button)
        }
        box.addChild(node: Phosphor.label("HANGING UP ABANDONS THIS GAME.", color: Phosphor.dim, size: 12))
        return box
    }

    /// The game in brief, for a first-time player: each mode, the
    /// controls, and the contract's rules. It names no tuning number, so a
    /// balance change cannot make it wrong.
    static func howToPlay(close: @escaping () -> Void) -> Control {
        let box = Phosphor.vbox(separation: 8)
        box.customMinimumSize = Vector2(x: 860, y: 0)
        box.addChild(node: Phosphor.label("HOW TO PLAY", color: Phosphor.bright, size: 28))
        box.addChild(node: Phosphor.label("THE MODES", color: Phosphor.amber))
        for mode in MenuView.Mode.allCases {
            box.addChild(
                node: Phosphor.label("  \(mode.title): " + mode.briefing.joined(separator: " "), size: 14))
        }
        let sections: [(String, [String])] = [
            (
                "CONTROLS",
                [
                    "CLICK A CARD TO RUN IT. HOVER A CARD OR A NODE FOR ITS FULL RULES.",
                    "ESC PAUSES: RESUME, THIS PAGE, OR HANG UP TO THE MENU. M MUTES THE MUSIC.",
                ]
            ),
            (
                "A CONTRACT",
                [
                    "YOU START ON ENTRY. CLICK A NODE ON THE MAP: DIAL IN, SCAN IT (?) OR HOLD IT (!).",
                    "EACH NODE YOU OWN WORKS FOR YOU EVERY TICK. THE SYSOP TAKES NODES BACK.",
                    "IN A FIGHT, BREAK THE MACHINE'S LAYERS FROM THE TOP DOWN. CARDS COST CYCLES.",
                    "THE ICE ACTS WHEN YOU END THE TURN. ITS NEXT MOVE IS SHOWN OVER IT.",
                    "INTEGRITY 0 ENDS THE RUN. A FULL TRACE BAR: NO CARRIER.",
                    "AFTER A FIGHT, TAKE ONE LOOT CARD OR SKIP TO KEEP THE DECK LEAN.",
                ]
            ),
        ]
        for (heading, lines) in sections {
            box.addChild(node: Phosphor.label(heading, color: Phosphor.amber))
            for line in lines { box.addChild(node: Phosphor.label("  " + line, size: 14)) }
        }
        box.addChild(node: Phosphor.button("BACK", action: close))
        return box
    }

    private static func choice(_ title: String, _ detail: String, action: @escaping () -> Void) -> Button {
        let button = Phosphor.button(title + "\n\n" + detail, action: action)
        button.customMinimumSize = Vector2(x: 300, y: 130)
        return button
    }
}
