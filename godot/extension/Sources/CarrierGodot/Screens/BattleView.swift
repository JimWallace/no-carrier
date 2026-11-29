import CarrierCore
import SwiftGodot

/// A node fight: you on the left, the machine and its ICE on the right,
/// your hand along the bottom. Click a card (or drag it up) to run it; END
/// TURN lets the ICE act.
///
/// The screen leaves the hand and the two piles empty: `HandLayer` draws
/// them over the places in `Anchors`, and moves the cards between them.
enum BattleView {
    static var cardSize: Vector2 { Vector2(x: 176, y: 230) }

    /// The empty places that `HandLayer` draws the cards over.
    struct Anchors {
        let hand: Control
        let draw: Control
        let discard: Control
        /// Where a played card shows before it goes to its pile.
        let stage: Control
        /// Where a daemon goes when it starts.
        let rig: Control
    }

    static func make(
        _ session: ContractSession, node: Int, fight: FightState, send: @escaping (ContractAction) -> Void
    ) -> (page: Control, anchors: Anchors) {
        let root = Phosphor.vbox(separation: 10)
        root.addChild(node: header(session, node: node, fight: fight))

        let arena = Phosphor.hbox(separation: 24)
        arena.sizeFlagsVertical = .expandFill
        let rig = player(session, fight: fight)
        arena.addChild(node: rig)
        let stage = ice(session)
        arena.addChild(node: stage)
        arena.addChild(node: machine(fight))
        root.addChild(node: arena)

        root.addChild(node: LogPanel.make(session.log, lines: 4))
        let (row, hand, draw, discard) = handRow(send: send)
        root.addChild(node: row)
        return (root, Anchors(hand: hand, draw: draw, discard: discard, stage: stage, rig: rig))
    }

    private static func header(_ session: ContractSession, node: Int, fight: FightState) -> Control {
        let machine = fight.machine
        let row = Phosphor.hbox(separation: 24)
        row.addChild(
            node: Phosphor.label(
                "NODE \(node): \(machine.osName) \(machine.osVersion)", color: Phosphor.bright, size: 20))
        row.addChild(node: Phosphor.label("\(machine.orgName)  \(machine.hostname)"))
        row.addChild(node: Phosphor.spacer())
        row.addChild(node: Phosphor.label("TURN \(fight.turn)"))
        row.addChild(
            node: Phosphor.bar(
                "TRACE", value: fight.trace, of: session.state.rules.tuning.trace.max, color: Phosphor.red))
        return Phosphor.panel(row)
    }

    private static func player(_ session: ContractSession, fight: FightState) -> Control {
        let daemons = fight.daemons.compactMap { session.content.card($0.cardID) }
        return RigPanel.make(
            RigPanel.Model(
                integrity: fight.integrity, maxIntegrity: fight.rig.maxIntegrity, proxy: fight.proxy,
                cycles: fight.cycles, maxCycles: fight.rig.cycles,
                ramUsed: daemons.reduce(0) { $0 + ($1.daemon?.ram ?? 0) }, ram: fight.rig.ram,
                thorns: fight.retaliation, daemons: daemons.map { ($0.name, $0.headline) }))
    }

    /// The ICE programs in the middle, as the enemies.
    private static func ice(_ session: ContractSession) -> Control {
        let center = CenterContainer()
        center.sizeFlagsHorizontal = .expandFill
        let row = Phosphor.hbox(separation: 20)
        let telegraphs = session.telegraphs()
        if telegraphs.isEmpty {
            row.addChild(node: Phosphor.label("NO ICE ON THIS MACHINE", color: Phosphor.dim, size: 20))
        }
        for telegraph in telegraphs {
            let name = session.content.iceDefinition(telegraph.iceID)?.name ?? telegraph.iceID.uppercased()
            row.addChild(node: ICEView.make(name: name, intents: telegraph.intents.map(\.label)))
        }
        center.addChild(node: row)
        return center
    }

    private static func machine(_ fight: FightState) -> Control {
        LayerStack.make(
            layers: fight.machine.layers, current: fight.currentLayerIndex, transfer: fight.transfer,
            weak: fight.revealed ? fight.machine.weak : nil, resist: fight.revealed ? fight.machine.resist : nil)
    }

    /// The places for the draw pile, the hand and the discard pile, and
    /// the turn buttons.
    private static func handRow(
        send: @escaping (ContractAction) -> Void
    ) -> (row: Control, hand: Control, draw: Control, discard: Control) {
        let row = Phosphor.hbox(separation: 10)
        let draw = place(width: 70)
        row.addChild(node: draw)
        let hand = place(width: 0)
        hand.sizeFlagsHorizontal = .expandFill
        row.addChild(node: hand)
        let discard = place(width: 70)
        row.addChild(node: discard)
        let buttons = Phosphor.vbox(separation: 8)
        buttons.sizeFlagsVertical = .shrinkCenter
        let end = Phosphor.button("END TURN") { send(.fight(.endTurn)) }
        end.customMinimumSize = Vector2(x: 140, y: 64)
        buttons.addChild(node: end)
        buttons.addChild(node: Phosphor.button("LOGOUT") { send(.fight(.logout)) })
        row.addChild(node: buttons)
        return (row, hand, draw, discard)
    }

    /// An empty control that holds a place in the row.
    private static func place(width: Float) -> Control {
        let place = Control()
        place.customMinimumSize = Vector2(x: width, y: cardSize.y + 10)
        place.mouseFilter = .ignore
        return place
    }
}
