import CarrierCore
import SwiftGodot

/// The hand over the breach and the battle (`HandLayer`): one layer that
/// outlives each redraw, so that the cards can move.
extension NoCarrierGame {
    /// How to sync the hand for one redraw.
    struct HandSync {
        var deck: HandLayer.Deck
        var change: HandLayer.Change
        var anchors: HandLayer.Anchors?
        var cardSize: Vector2
        /// The fight the hand belongs to, by node; nil for a breach.
        var node: Int?
        var schedule: HandLayer.Schedule
        var interactive: Bool
    }

    /// Takes the hand down, for a new deck or a screen without one.
    func dropHand() {
        hand?.dismantle()
        hand = nil
        handNode = nil
    }

    /// `page` with the hand over it, synced as `sync` says. The hand
    /// carries on from the last redraw of the same deck, and starts afresh
    /// otherwise.
    func withHand(_ page: Control, _ sync: HandSync, play: @escaping (Int) -> Void) -> Control {
        guard let anchors = sync.anchors else { return page }
        let cardSize = sync.cardSize
        let node = sync.node
        let layer: HandLayer
        if let hand, handNode == node, hand.cardSize == cardSize {
            layer = hand
            layer.detach()
        } else {
            dropHand()
            layer = HandLayer(cardSize: cardSize)
            hand = layer
            handNode = node
        }
        layer.sync(
            sync.deck, change: sync.change, anchors: anchors, schedule: sync.schedule, interactive: sync.interactive,
            play: play)
        let holder = Control()
        holder.sizeFlagsHorizontal = .expandFill
        holder.sizeFlagsVertical = .expandFill
        holder.mouseFilter = .ignore
        page.setAnchorsAndOffsetsPreset(.fullRect)
        holder.addChild(node: page)
        holder.addChild(node: layer.root)
        return holder
    }

    /// The battle screen with the hand over it.
    func battle(
        _ session: ContractSession, node: Int, fight: FightState, interactive: Bool,
        send: @escaping (ContractAction) -> Void
    ) -> Control {
        let (view, anchors) = BattleView.make(session, node: node, fight: fight, send: send)
        let flags = session.state.rules.flags
        let cards: [HandLayer.Deck.Card] = fight.hand.enumerated().compactMap { index, instance in
            guard let card = session.content.card(instance.cardID)?.under(flags) else { return nil }
            let refusal = session.refusal(forPlaying: index)
            return HandLayer.Deck.Card(uid: instance.uid, look: refusal?.shortLabel ?? "") { arriving in
                CardView.face(card, refusal: refusal, arriving: arriving, seed: instance.uid)
            }
        }
        let deck = HandLayer.Deck(
            hand: cards, drawPile: fight.drawPile.map(\.uid), discardPile: fight.discardPile.map(\.uid),
            running: fight.daemons.map(\.uid), all: fight.allCards.map(\.uid))
        // The engine's events say what the state alone cannot: that the
        // whole hand went to the discard pile, and a reshuffle.
        let events =
            contractAction == nil
            ? []
            : session.lastEvents.compactMap { event -> Event? in
                if case .fight(let event) = event { event } else { nil }
            }
        var change = HandLayer.Change()
        if case .fight(.play(let index))? = contractAction { change.played = index }
        for event in events {
            switch event {
            case .handDiscarded: change.turnEnded = true
            case .deckReshuffled(let count): change.reshuffled += count
            default: break
            }
        }
        let sync = HandSync(
            deck: deck, change: change, anchors: anchors, cardSize: BattleView.cardSize, node: node, schedule: .now,
            interactive: interactive)
        return withHand(view, sync) { index in send(.fight(.play(handIndex: index))) }
    }

    /// One scripted mouse step, as if from the mouse.
    func click(_ step: PointerStep) {
        if step.kind == .escape {
            for pressed in [true, false] {
                let event = InputEventKey()
                event.keycode = .escape
                event.pressed = pressed
                Input.parseInputEvent(event)
            }
            Input.flushBufferedEvents()
            return
        }
        let position = Vector2(x: step.x, y: step.y)
        if step.kind == .move {
            let event = InputEventMouseMotion()
            event.position = position
            event.globalPosition = position
            if hand?.isHolding == true { event.buttonMask = .left }
            Input.parseInputEvent(event)
        }
        let presses: [Bool] =
            switch step.kind {
            case .click: [true, false]
            case .press: [true]
            case .release: [false]
            case .move, .escape: []
            }
        for pressed in presses {
            let event = InputEventMouseButton()
            event.buttonIndex = .left
            event.pressed = pressed
            event.position = position
            event.globalPosition = position
            Input.parseInputEvent(event)
        }
        Input.flushBufferedEvents()
    }

    /// The breach board with the hand over it, synced to what `events` did.
    /// The draw and the strike wait for the breach's timeline when the
    /// events will play out.
    func breachWithHand(
        _ view: Control, refs: BreachView.Refs, play: BreachPlay, events: [BreachEvent], played: Int?,
        click: @escaping (Int) -> Void
    ) -> Control {
        let refused = events.filter { if case .rejected = $0 { true } else { false } }.count
        let animates = !events.isEmpty && refused < events.count
        let reshuffled = events.reduce(0) { total, event in
            if case .reshuffled(let count) = event { total + count } else { total }
        }
        let turnEnded = events.contains { if case .handDiscarded = $0 { true } else { false } }
        let sync = HandSync(
            deck: BreachView.deck(play),
            change: HandLayer.Change(played: played, turnEnded: turnEnded, reshuffled: reshuffled),
            anchors: refs.anchors, cardSize: BreachCardView.size(compact: play.state.board != nil), node: nil,
            schedule: animates ? .onCue : .now,
            interactive: !play.state.isOver)
        let board = withHand(view, sync, play: click)
        refs.hand = hand
        return board
    }

    /// A card that the contract battle refused shakes.
    func shakeIfRefused(_ action: ContractAction) {
        guard case .fight(.play(let index)) = action,
            session?.lastEvents.contains(where: { if case .fight(.actionRejected) = $0 { true } else { false } })
                == true
        else { return }
        hand?.refuse(index)
    }
}
