import CarrierCore
import Foundation
import SwiftGodot

/// The hand in a fight, and the two piles beside it, drawn over the empty
/// places that `BattleView` leaves. It outlives the battle screen, which is
/// rebuilt after every action, so that a card can move: it flies from the
/// draw pile into a fan, rises when the mouse is on it, follows the mouse
/// when dragged, shows on the stage when played, and flies to the discard
/// pile at the end of the turn.
///
/// It reads the state and never changes it. After each action, `sync`
/// compares the new hand with the one it shows, by each card's `uid`, and
/// works out the flights from where each card went.
final class HandLayer {
    /// The node whose fight this is.
    let node: Int
    let root: Control
    private let content: ContentPack
    private var sprites: [CardSprite] = []
    /// The hand, as `uid`s, in the order of the state.
    private var hand: [Int] = []
    private var previous: FightState?
    private var anchors: BattleView.Anchors?
    private var send: (ContractAction) -> Void = { _ in }
    private var interactive = true
    private let drawPile = PileCounter("DRAW")
    private let discardPile = PileCounter("DISCARD")
    private var clock: Double = 0
    private var mouse = Vector2(x: -1000, y: -1000)
    private var hovered: Int?
    private var press: (uid: Int, at: Vector2, dragging: Bool)?
    private var pointing = false

    /// Seconds for each kind of move. First guesses, for tuning by eye.
    private enum Timing {
        static let draw = 0.40
        static let drawStagger = 0.085
        static let toStage = 0.20
        static let onStage = 0.22
        static let toPile = 0.34
        static let discardStagger = 0.05
        static let reshuffle = 0.30
        static let reshuffleStagger = 0.035
        static let dissolve = 0.32
        static let shake = 0.35
        /// How fast a card in the fan eases to its place (per second).
        static let follow: Float = 16
    }

    private enum Fan {
        static let restScale: Float = 0.9
        static let hoverScale: Float = 1.12
        static let pileScale = PileCounter.scale
        static let maxTilt: Float = 0.07
        static let totalTilt: Float = 0.24
        /// How far up a card must be dragged, above the hand, to run.
        static let playLine: Float = 30
    }

    init(node: Int, content: ContentPack) {
        self.node = node
        self.content = content
        root = Control()
        root.setAnchorsAndOffsetsPreset(.fullRect)
        root.mouseFilter = .ignore
        root.addChild(node: drawPile.node)
        root.addChild(node: discardPile.node)
    }

    /// True when nothing moves: no flight, no shake, every card at rest.
    var isSettled: Bool {
        guard layoutReady else { return false }
        return sprites.allSatisfy { sprite in
            sprite.legs.isEmpty && sprite.shake <= 0 && !sprite.held
                && sprite.pose.distance(to: slotPose(for: sprite.uid)) < 1
        }
    }

    /// True while the mouse holds a card.
    var isHolding: Bool { press != nil }

    // MARK: - Following the state

    /// Shows `fight`, the state after `action` and its `events` (no action
    /// for the first draw).
    func sync(
        fight: FightState, action: ContractAction?, events: [Event], refusals: [RejectReason?],
        anchors: BattleView.Anchors, interactive: Bool, send: @escaping (ContractAction) -> Void
    ) {
        self.anchors = anchors
        self.send = send
        self.interactive = interactive
        if !interactive { release() }
        let old = hand
        let new = fight.hand.map(\.uid)
        // At the end of a turn the whole hand goes to the discard pile, and
        // the same cards can come back in the new hand after a reshuffle.
        let turnEnded = events.contains { if case .handDiscarded = $0 { true } else { false } }
        let reshuffled = events.reduce(0) { total, event in
            if case .deckReshuffled(let count) = event { total + count } else { total }
        }
        let kept = turnEnded ? [] : old.filter { new.contains($0) }
        let removed = old.filter { !kept.contains($0) }
        let added = new.filter { !kept.contains($0) }
        let refusal = { (index: Int) -> RejectReason? in refusals.indices.contains(index) ? refusals[index] : nil }
        var played: Int?
        if case .fight(.play(let index)) = action, old.indices.contains(index), removed.contains(old[index]) {
            played = old[index]
        }

        // Cards that left the hand go where the state put them: the played
        // card by way of the stage, the rest from the right, one by one.
        var stagger = 0.0
        for uid in removed.reversed() {
            guard let sprite = sprite(uid) else { continue }
            finishCounts(sprite)
            sprite.inHand = false
            sprite.held = false
            let destination = leg(toWhereverIn: fight, uid: uid, reshuffled: reshuffled > 0)
            if uid == played {
                sprite.legs = [
                    CardLeg(
                        target: .place(.stage, rotation: 0, scale: 1.05, alpha: 1, glow: 1),
                        duration: Timing.toStage, ease: .out),
                    { var leg = destination; leg.delay = Timing.onStage; return leg }(),
                ]
            } else {
                var leg = destination
                leg.delay = stagger
                stagger += Timing.discardStagger
                sprite.legs = [leg]
            }
            sprite.legBegan = nil
            sprite.legFrom = nil
        }
        var drawStart = stagger > 0 ? stagger + Timing.toPile * 0.6 : (played == nil ? 0 : 0.12)

        // A reshuffle: card backs cross from the discard pile to the draw pile.
        if reshuffled > 0 {
            let backs = min(reshuffled, 8)
            discardPile.offset += reshuffled
            drawPile.offset -= reshuffled
            for index in 0..<backs {
                let weight = index == 0 ? reshuffled - (backs - 1) : 1
                let back = CardSprite(
                    uid: -1, cardID: "", node: CardView.back(), refusal: nil,
                    pose: CardPose(position: .zero, alpha: 0), inHand: false)
                back.legs = [
                    CardLeg(
                        target: .place(.discard, rotation: 0, scale: Fan.pileScale, alpha: 1, glow: 0),
                        duration: 0, delay: drawStart + Double(index) * Timing.reshuffleStagger),
                    CardLeg(
                        target: .place(.draw, rotation: 0, scale: Fan.pileScale, alpha: 1, glow: 0),
                        duration: Timing.reshuffle, lift: 90, departs: .discard(-weight), arrives: .draw(weight)),
                ]
                add(back)
            }
            drawStart += Timing.reshuffle + Double(backs) * Timing.reshuffleStagger
        }

        // Cards that came into the hand fly from the draw pile, or appear on
        // the stage when the ICE put them there.
        var drawn = 0
        for uid in added {
            guard let index = fight.hand.firstIndex(where: { $0.uid == uid }) else { continue }
            let instance = fight.hand[index]
            guard let face = face(instance.cardID, refusal: refusal(index)) else { continue }
            let fromPile = old.contains(uid) || (previous?.allCards.contains { $0.uid == uid } ?? true)
            let sprite = CardSprite(
                uid: uid, cardID: instance.cardID, node: face, refusal: refusal(index),
                pose: CardPose(position: .zero, alpha: 0), inHand: true)
            sprite.arrived = false
            let start: CardTarget =
                fromPile
                ? .place(.draw, rotation: 0, scale: Fan.pileScale, alpha: 1, glow: 0)
                : .place(.stage, rotation: 0, scale: 0.6, alpha: 0, glow: 1)
            sprite.legs = [
                CardLeg(target: start, duration: 0, delay: drawStart + Double(drawn) * Timing.drawStagger),
                CardLeg(
                    target: .slot, duration: Timing.draw, lift: fromPile ? 50 : 0, ease: .outBack,
                    departs: fromPile ? .draw(-1) : nil),
            ]
            if fromPile {
                drawn += 1
                drawPile.offset += 1
            }
            add(sprite)
        }

        // The faces of cards that stayed: a refusal can come or go.
        for (index, instance) in fight.hand.enumerated() where kept.contains(instance.uid) {
            guard let sprite = sprite(instance.uid), sprite.refusal != refusal(index) else { continue }
            if let face = face(instance.cardID, refusal: refusal(index)) {
                sprite.replace(face: face, refusal: refusal(index))
            }
        }

        hand = new
        drawPile.actual = fight.drawPile.count
        discardPile.actual = fight.discardPile.count
        previous = fight
        if let hovered, !kept.contains(hovered) { self.hovered = nil }
    }

    /// Settles the pile counts that a card's unflown legs still owe, before
    /// its flight is replaced: a card discarded before it reached the hand.
    private func finishCounts(_ sprite: CardSprite) {
        for (index, leg) in sprite.legs.enumerated() {
            if index > 0 || sprite.legFrom == nil { apply(leg.departs) }
            apply(leg.arrives)
        }
        sprite.arrived = true
    }

    /// The last leg for a card that left the hand, to where `fight` has it.
    /// After a reshuffle, a card now in the draw pile or the hand went to
    /// the discard pile first.
    private func leg(toWhereverIn fight: FightState, uid: Int, reshuffled: Bool) -> CardLeg {
        let backAgain = reshuffled && (fight.drawPile + fight.hand).contains { $0.uid == uid }
        if backAgain || fight.discardPile.contains(where: { $0.uid == uid }) {
            discardPile.offset -= 1
            return CardLeg(
                target: .place(.discard, rotation: 0, scale: Fan.pileScale, alpha: 1, glow: 0),
                duration: Timing.toPile, lift: 70, arrives: .discard(1))
        }
        if fight.drawPile.contains(where: { $0.uid == uid }) {
            drawPile.offset -= 1
            return CardLeg(
                target: .place(.draw, rotation: 0, scale: Fan.pileScale, alpha: 1, glow: 0),
                duration: Timing.toPile, lift: 70, arrives: .draw(1))
        }
        if fight.daemons.contains(where: { $0.uid == uid }) {
            return CardLeg(
                target: .place(.rig, rotation: 0, scale: 0.2, alpha: 0, glow: 1), duration: Timing.toPile,
                lift: 40, ease: .in)
        }
        return CardLeg(target: .dissolve, duration: Timing.dissolve, ease: .out)
    }

    // MARK: - Each frame

    func update(delta: Double) {
        guard layoutReady else { return }
        clock += delta
        if interactive, press == nil || press?.dragging == false {
            let local = root.getLocalMousePosition()
            mouse = local
            hovered = hit(local)
        }
        setPointing(interactive && (hovered != nil || press != nil))

        let follow = 1 - Float(exp(-Double(Timing.follow) * delta))
        for sprite in sprites {
            if sprite.shake > 0 { sprite.shake = max(0, sprite.shake - delta) }
            if !sprite.legs.isEmpty {
                fly(sprite)
            } else if sprite.held {
                drag(sprite, delta: delta)
            } else if sprite.inHand {
                sprite.pose = sprite.pose.lerp(to: slotPose(for: sprite.uid), follow)
            }
            let shake = sprite.shake > 0 ? Float(sin(sprite.shake * 55) * 9 * sprite.shake / Timing.shake) : 0
            sprite.draw(offset: shake)
        }
        let finished = sprites.filter { $0.legs.isEmpty && !$0.inHand }
        for sprite in finished { sprite.node.queueFree() }
        sprites.removeAll { $0.legs.isEmpty && !$0.inHand }
        order()
        // After the cards, so that a card that lands this frame counts.
        drawPile.place(in: rect(of: anchors?.draw), delta: delta)
        discardPile.place(in: rect(of: anchors?.discard), delta: delta)
    }

    private func fly(_ sprite: CardSprite) {
        guard let leg = sprite.legs.first else { return }
        let began = sprite.legBegan ?? clock
        sprite.legBegan = began
        let elapsed = clock - began - leg.delay
        guard elapsed >= 0 else { return }
        if sprite.legFrom == nil {
            sprite.legFrom = sprite.pose
            if case .slot = leg.target { sprite.arrived = true }
            apply(leg.departs)
        }
        let from = sprite.legFrom ?? sprite.pose
        let progress = leg.duration > 0 ? Float(min(1, elapsed / leg.duration)) : 1
        let to = pose(for: leg.target, sprite: sprite, from: from)
        var pose = from.lerp(to: to, leg.ease.apply(progress))
        pose.position.y -= leg.lift * 4 * progress * (1 - progress)
        sprite.pose = pose
        if progress >= 1 {
            apply(leg.arrives)
            sprite.legs.removeFirst()
            sprite.legBegan = nil
            sprite.legFrom = nil
        }
    }

    private func drag(_ sprite: CardSprite, delta: Double) {
        let follow = 1 - Float(exp(-30 * delta))
        let before = sprite.pose.position
        var pose = sprite.pose
        pose.position = before + (mouse - before).times(follow)
        let lean = max(-0.25, min(0.25, (pose.position.x - before.x) * 0.012))
        pose.rotation += (lean - pose.rotation) * follow
        pose.scale += (1 - pose.scale) * follow
        let ready = sprite.refusal == nil && mouse.y < playLine
        pose.glow += ((ready ? 0.6 : 0) - pose.glow) * follow
        pose.alpha = 1
        sprite.pose = pose
    }

    private func apply(_ event: PileEvent?) {
        switch event {
        case .draw(let change)?: drawPile.change(by: change)
        case .discard(let change)?: discardPile.change(by: change)
        case nil: break
        }
    }

    /// Draws the cards back to front: the fan left to right, then the
    /// hovered card, the cards in flight and the held card.
    private func order() {
        let ranked = sprites.enumerated().sorted { lhs, rhs in
            let left = rank(lhs.element)
            let right = rank(rhs.element)
            return left == right ? lhs.offset < rhs.offset : left < right
        }
        var index: Int32 = 2
        for (_, sprite) in ranked {
            if sprite.node.getIndex() != index { root.moveChild(childNode: sprite.node, toIndex: index) }
            index += 1
        }
    }

    private func rank(_ sprite: CardSprite) -> Int {
        if sprite.held { return 400 }
        if !sprite.inHand { return 300 }
        if sprite.uid == hovered { return 200 }
        if !sprite.legs.isEmpty { return 100 + (hand.firstIndex(of: sprite.uid) ?? 0) }
        return hand.firstIndex(of: sprite.uid) ?? 0
    }

    // MARK: - Where things go

    private var layoutReady: Bool { (anchors?.hand.getSize().x ?? 0) > 0 }

    private var handRect: Rect2 { rect(of: anchors?.hand) }

    private var playLine: Float { handRect.position.y - Fan.playLine }

    private func rect(of control: Control?) -> Rect2 {
        guard let control else { return Rect2() }
        return Rect2(position: control.getGlobalPosition() - root.getGlobalPosition(), size: control.getSize())
    }

    private func pose(for target: CardTarget, sprite: CardSprite, from: CardPose) -> CardPose {
        switch target {
        case .slot:
            return slotPose(for: sprite.uid)
        case .place(let place, let rotation, let scale, let alpha, let glow):
            let control: Control? =
                switch place {
                case .draw: anchors?.draw
                case .discard: anchors?.discard
                case .stage: anchors?.stage
                case .rig: anchors?.rig
                }
            let area = rect(of: control)
            var center = area.position + area.size.times(0.5)
            if place == .stage { center.y = min(center.y, handRect.position.y - 170) }
            return CardPose(position: center, rotation: rotation, scale: scale, alpha: alpha, glow: glow)
        case .dissolve:
            var pose = from
            pose.position.y -= 40
            pose.scale *= 1.25
            pose.alpha = 0
            pose.glow = 1
            return pose
        }
    }

    /// The card's place in the fan. The hand arcs and tilts a little; the
    /// hovered card stands up straight, whole, and its neighbours make room.
    private func slotPose(for uid: Int) -> CardPose {
        let placed = hand.filter { uid in sprite(uid)?.isPlaced ?? false }
        let area = handRect
        guard let index = placed.firstIndex(of: uid) ?? hand.firstIndex(of: uid) else {
            return CardPose(position: area.position + area.size.times(0.5))
        }
        let count = max(placed.count, 1)
        let width = BattleView.cardSize.x * Fan.restScale
        let height = BattleView.cardSize.y * Fan.restScale
        let step = count > 1 ? min(width * 0.94, (area.size.x - width) / Float(count - 1)) : 0
        let offset = Float(index) - Float(count - 1) / 2
        let tilt = min(Fan.maxTilt, count > 1 ? Fan.totalTilt / Float(count - 1) : 0)
        var position = Vector2(
            x: area.position.x + area.size.x / 2 + offset * step,
            y: area.position.y + area.size.y - height / 2 + abs(offset) * abs(offset) * 2.5)
        var pose = CardPose(position: position, rotation: offset * tilt, scale: Fan.restScale)
        if let hovered, let hoveredIndex = placed.firstIndex(of: hovered) {
            if hovered == uid {
                let tall = BattleView.cardSize.y * Fan.hoverScale
                position.y = area.position.y + area.size.y - tall / 2 - 2
                pose = CardPose(position: position, rotation: 0, scale: Fan.hoverScale, glow: 0.15)
            } else {
                let room = max(0, width * (Fan.hoverScale + 1) / 2 + 8 - step)
                let distance = Float(index - hoveredIndex)
                pose.position.x += (distance > 0 ? room : -room) / abs(distance).squareRoot()
            }
        }
        return pose
    }

    // MARK: - The mouse

    /// Handles a mouse event. Returns true when the event was on a card, so
    /// that nothing under the card takes it.
    func handle(_ event: InputEvent) -> Bool {
        guard interactive, layoutReady else { return false }
        if let motion = event as? InputEventMouseMotion {
            mouse = motion.position - root.getGlobalPosition()
            if var current = press, !current.dragging, (mouse - current.at).length() > 8 {
                current.dragging = true
                press = current
                sprite(current.uid)?.held = true
            }
            return press != nil
        }
        guard let button = event as? InputEventMouseButton, button.buttonIndex == .left else { return false }
        mouse = button.position - root.getGlobalPosition()
        if button.pressed {
            guard let uid = hit(mouse) else { return false }
            press = (uid, mouse, false)
            hovered = uid
            return true
        }
        guard let current = press else { return false }
        press = nil
        sprite(current.uid)?.held = false
        if current.dragging {
            if mouse.y < playLine { play(current.uid) }
        } else if hit(mouse) == current.uid {
            play(current.uid)
        }
        return true
    }

    private func play(_ uid: Int) {
        guard let index = hand.firstIndex(of: uid), let sprite = sprite(uid) else { return }
        if sprite.refusal != nil { sprite.shake = Timing.shake }
        // A refused play is sent too: the log says why.
        send(.fight(.play(handIndex: index)))
    }

    /// The card under `point`: the hovered one first, so that it does not
    /// flicker, then the one drawn on top.
    private func hit(_ point: Vector2) -> Int? {
        let placed = sprites.filter { $0.inHand && $0.legs.isEmpty && !$0.held }
        if let hovered, let sprite = placed.first(where: { $0.uid == hovered }), sprite.contains(point) {
            return hovered
        }
        let onTop = placed.sorted { (hand.firstIndex(of: $0.uid) ?? 0) > (hand.firstIndex(of: $1.uid) ?? 0) }
        return onTop.first { $0.contains(point) }?.uid
    }

    private func release() {
        if let press { sprite(press.uid)?.held = false }
        press = nil
        hovered = nil
        setPointing(false)
    }

    private func setPointing(_ on: Bool) {
        guard on != pointing else { return }
        pointing = on
        Input.setDefaultCursorShape(on ? .pointingHand : .arrow)
    }

    /// Takes the layer down: the cursor goes back to the arrow.
    func dismantle() {
        release()
        root.getParent()?.removeChild(node: root)
        root.queueFree()
    }

    // MARK: - Helpers

    /// The card in the hand with this `uid` (a copy of it can still be on
    /// its way to a pile).
    private func sprite(_ uid: Int) -> CardSprite? {
        sprites.first { $0.uid == uid && $0.inHand }
    }

    private func add(_ sprite: CardSprite) {
        sprites.append(sprite)
        root.addChild(node: sprite.node)
        sprite.node.setSize(BattleView.cardSize)
        sprite.draw(offset: 0)
    }

    private func face(_ cardID: String, refusal: RejectReason?) -> Control? {
        content.card(cardID).map { CardView.face($0, refusal: refusal) }
    }
}

