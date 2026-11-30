import CarrierCore
import SwiftGodot

/// The title menu, ESC's pause and the contract's Storage-full choice: the
/// screens round the games, which change no rule state of their own.
extension NoCarrierGame {
    /// Draws the title menu, with HOW TO PLAY over it when open.
    func showMenu() {
        guard let content else { return }
        menuShown = true
        crt?.visible = true
        let actions = MenuView.Actions(
            mode: { [weak self] mode in
                self?.menuChoice.mode = mode
                self?.showMenu()
            },
            objective: { [weak self] id in
                self?.menuChoice.objectiveID = id
                self?.showMenu()
            },
            seedChanged: { [weak self] text in
                self?.menuChoice.seedText = text
                self?.menuChoice.seedError = nil
            },
            dial: { [weak self] in self?.dialFromMenu() },
            help: { [weak self] in
                self?.helpOpen = true
                self?.showMenu()
            },
            quit: { [weak self] in self?.getTree()?.quit() })
        let page = MenuView.make(content, choice: menuChoice, actions: actions)
        replace(with: helpOpen ? Overlay.over(page, Overlay.howToPlay { [weak self] in self?.escape() }) : page)
        if !launch.startsGame { GD.print("NO CARRIER: MENU") }
    }

    /// DIAL IN: the chosen mode at the typed seed, or a random one.
    func dialFromMenu() {
        let text = menuChoice.seedText
        let seed = Seed.parse(text)
        if !text.allSatisfy({ $0 == " " }) && seed == nil {
            menuChoice.seedError = "NOT A SEED: \(text.uppercased())"
            showMenu()
            return
        }
        // Only the launch's settings carry over, not its scripted game.
        var options = LaunchOptions(arguments: [])
        options.music = launch.music
        options.musicAudition = launch.musicAudition
        options.liveGap = launch.liveGap
        options.noCRT = launch.noCRT
        options.mode = menuChoice.mode.rawValue
        options.objective = menuChoice.objectiveID
        options.seed = seed
        start(options)
    }

    /// HANG UP: ends whatever game is on, without a word to its engine, and
    /// shows the menu.
    func toMenu() {
        closePause()
        resetGame()
        music?.stop()
        music = nil
        showMenu()
    }

    /// ESC: closes HOW TO PLAY, then the pause; in a game, pauses it. Not
    /// while an animation or a dial transition runs (it would hang up under
    /// a tween still drawing the old screen), nor while a card is held.
    func escape() {
        if pause == nil, animating || hand?.isHolding == true { return }
        if helpOpen {
            helpOpen = false
            if menuShown { showMenu() } else { showPause() }
            return
        }
        if replacingLoot != nil {
            replacingLoot = nil
            redraw()
            return
        }
        if menuShown { return }
        if pause == nil { showPause() } else { closePause() }
    }

    /// The pause, on its own layer over the game and its hand, so a redraw
    /// under it leaves it be. The game's own input waits while it is open.
    func showPause() {
        pause?.queueFree()
        let dialog =
            helpOpen
            ? Overlay.howToPlay { [weak self] in self?.escape() }
            : Overlay.paused(
                resume: { [weak self] in self?.closePause() },
                help: { [weak self] in
                    self?.helpOpen = true
                    self?.showPause()
                },
                menu: { [weak self] in self?.toMenu() })
        let veil = Overlay.over(Control(), dialog)
        veil.setAnchorsAndOffsetsPreset(.fullRect)
        // A canvas layer does not inherit the root's theme.
        veil.theme = theme
        let layer = CanvasLayer()
        // Under the CRT (layer 100), over everything else.
        layer.layer = 50
        layer.addChild(node: veil)
        addChild(node: layer)
        pause = layer
        // A game button keeps the keyboard focus, and Enter would press it
        // under the veil.
        getViewport()?.guiReleaseFocus()
    }

    func closePause() {
        pause?.queueFree()
        pause = nil
        helpOpen = false
    }

    /// The contract's loot. With Storage full, picking a card asks which
    /// deck card it replaces.
    func loot(_ session: ContractSession, choices: [String]) -> Control {
        if let pick = replacingLoot, choices.indices.contains(pick) {
            return Overlay.replace(
                session, taking: choices[pick],
                delete: { [weak self] index in
                    self?.replacingLoot = nil
                    self?.send(.takeReward(choice: pick, replacing: index))
                },
                cancel: { [weak self] in self?.escape() })
        }
        let full = session.state.deck.count >= session.state.storage
        return Overlay.reward(
            session, choices: choices,
            pick: { [weak self] index in
                if full {
                    self?.replacingLoot = index
                    self?.redraw()
                } else {
                    self?.send(.takeReward(choice: index, replacing: nil))
                }
            },
            skip: { [weak self] in self?.send(.skipReward) })
    }
}
