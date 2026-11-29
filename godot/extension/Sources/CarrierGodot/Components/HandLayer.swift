import Foundation
import SwiftGodot

/// The hand, and the draw and discard piles beside it, drawn over the empty
/// places that a screen leaves (`HandLayer.Anchors`). It outlives the screen,
/// which is rebuilt after every action, so that a card can move: it flies
/// from the draw pile into a fan, rises when the mouse is on it, follows the
/// mouse when dragged, is played (to the stage, or at what it hits), and
/// goes to the discard pile.
///
/// It reads a mode's state (`HandLayer.Deck`) and never changes it. After
/// each action, `sync` compares the new hand with the one it shows, by each
/// card's `uid`, and works out the flights from where each card went. The
/// breach (`BreachTimeline`) cues the draw and the strike itself, so that
/// they land in step with its other beats; the contract battle lets them go
/// at once.
final class HandLayer {
    /// What the layer shows: a mode's hand and piles, by `uid`.
    struct Deck {
        struct Card {
            let uid: Int
            /// Changes when the face must be drawn again (a refusal came or
            /// went, drop mode began).
            let look: String
            let make: () -> Control
        }

        var hand: [Card]
        var drawPile: [Int]
        var discardPile: [Int]
        /// Cards running in RAM (daemons).
        var running: [Int] = []
        /// Every card in the deck, anywhere.
        var all: [Int]
    }

    /// What the last action did to the hand, beyond what the state shows.
    struct Change {
        /// The hand position that was played, if the action played one.
        var played: Int?
        /// The whole hand went to the discard pile (the end of a turn).
        var turnEnded = false
        /// How many cards the discard pile gave back to the draw pile.
        var reshuffled = 0
    }

    /// The empty places that the layer draws the cards over.
    struct Anchors {
        let hand: Control
        let draw: Control
        let discard: Control
        /// Where a played card shows before it goes to its pile.
        let stage: Control
        /// Where a daemon goes when it starts.
        let running: Control
    }

    /// When the flights of an action start.
    enum Schedule {
        /// At once.
        case now
        /// When `deal(at:)` and `strike(...)` say (the breach's timeline).
        /// A card still waiting after `Timing.cueDeadline` goes anyway.
        case onCue
    }

    let root: Control
    let cardSize: Vector2
    private var sprites: [CardSprite] = []
    /// The hand, as `uid`s, in the order of the state.
    private var hand: [Int] = []
    private var deck: Deck?
    private var anchors: Anchors?
    private var play: (Int) -> Void = { _ in }
    private var interactive = true
    private let drawPile: PileCounter
    private let discardPile: PileCounter
    private var clock: Double = 0
    private var mouse = Vector2(x: -1000, y: -1000)
    private var hovered: Int?
    private var press: (uid: Int, at: Vector2, dragging: Bool)?
    private var pointing = false

    /// Seconds for each kind of move. First guesses, for tuning by eye.
    enum Timing {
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
        static let cueDeadline = 8.0
        /// How fast a card in the fan eases to its place (per second).
        static let follow: Float = 16
    }

    private enum Fan {
        static let restScale: Float = 0.9
        static let hoverScale: Float = 1.12
        static let maxTilt: Float = 0.07
        static let totalTilt: Float = 0.24
        /// How far up a card must be dragged, above the hand, to run.
        static let playLine: Float = 30
    }

    init(cardSize: Vector2) {
        self.cardSize = cardSize
        root = Control()
        root.setAnchorsAndOffsetsPreset(.fullRect)
        root.mouseFilter = .ignore
        drawPile = PileCounter("DRAW", cardSize: cardSize)
        discardPile = PileCounter("DISCARD", cardSize: cardSize)
        root.addChild(node: drawPile.node)
        root.addChild(node: discardPile.node)
    }

    private var pileScale: Float { PileCounter.scale }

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

    /// Shows `deck`, the state after an action that did `change`. `play` is
    /// called with a hand position when a card is clicked or dragged up.
    func sync(
        _ deck: Deck, change: Change, anchors: Anchors, schedule: Schedule = .now, interactive: Bool = true,
        play: @escaping (Int) -> Void
    ) {
        self.anchors = anchors
        self.play = play
        self.interactive = interactive
        if !interactive { release() }
        let before = self.deck
        let old = hand
        let new = deck.hand.map(\.uid)
        // At the end of a turn the whole hand goes to the discard pile, and
        // the same cards can come back in the new hand after a reshuffle.
        let kept = change.turnEnded ? [] : old.filter { new.contains($0) }
        let removed = old.filter { !kept.contains($0) }
        let added = new.filter { !kept.contains($0) }
        let played = change.played.flatMap { old.indices.contains($0) ? old[$0] : nil }.flatMap {
            removed.contains($0) ? $0 : nil
        }
        let waits = schedule == .onCue ? clock + Timing.cueDeadline : nil

        // Cards that left the hand go where the state put them: the played
        // card by way of the stage, the rest from the right, one by one.
        var stagger = 0.0
        for uid in removed.reversed() {
            guard let sprite = sprite(uid) else { continue }
            finishCounts(sprite)
            sprite.inHand = false
            sprite.held = false
            let destination = leg(to: deck, uid: uid, reshuffled: change.reshuffled > 0)
            if uid == played {
                sprite.legs = [
                    CardLeg(
                        target: .place(.stage, rotation: 0, scale: 1.05, alpha: 1, glow: 1),
                        duration: Timing.toStage, ease: .out),
                    {
                        var leg = destination
                        leg.delay = Timing.onStage
                        return leg
                    }(),
                ]
                sprite.played = true
                sprite.waitUntil = waits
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
        if change.reshuffled > 0 {
            drawStart += shuffleBack(change.reshuffled, at: drawStart, waits: waits)
        }

        // Cards that came into the hand fly from the draw pile, or appear on
        // the stage when they are new to the deck (malware the ICE put there).
        var drawn = 0
        for uid in added {
            guard let card = deck.hand.first(where: { $0.uid == uid }) else { continue }
            let fromPile = old.contains(uid) || (before?.all.contains(uid) ?? true)
            let sprite = CardSprite(
                uid: uid, node: card.make(), look: card.look, pose: CardPose(position: .zero, alpha: 0), inHand: true)
            sprite.arrived = false
            let start: CardTarget =
                fromPile
                ? .place(.draw, rotation: 0, scale: pileScale, alpha: 1, glow: 0)
                : .place(.stage, rotation: 0, scale: 0.6, alpha: 0, glow: 1)
            sprite.legs = [
                CardLeg(target: start, duration: 0, delay: drawStart + Double(drawn) * Timing.drawStagger),
                CardLeg(
                    target: .slot, duration: Timing.draw, lift: fromPile ? 50 : 0, ease: .outBack,
                    departs: fromPile ? .draw(-1) : nil),
            ]
            sprite.waitUntil = waits
            sprite.dealt = true
            sprite.order = drawn
            if fromPile {
                drawn += 1
                drawPile.offset += 1
            }
            add(sprite)
        }

        // The faces of cards that stayed: a refusal can come or go.
        for card in deck.hand where kept.contains(card.uid) {
            guard let sprite = sprite(card.uid), sprite.look != card.look else { continue }
            sprite.replace(face: card.make(), look: card.look)
        }

        hand = new
        drawPile.actual = deck.drawPile.count
        discardPile.actual = deck.discardPile.count
        self.deck = deck
        if let hovered, !kept.contains(hovered) { self.hovered = nil }
    }

    /// Card backs that cross from the discard pile to the draw pile, `at`
    /// seconds in: one for each of `count` cards, up to eight. Returns how
    /// long they take.
    private func shuffleBack(_ count: Int, at start: Double, waits: Double?) -> Double {
        let backs = min(count, 8)
        discardPile.offset += count
        drawPile.offset -= count
        for index in 0..<backs {
            let weight = index == 0 ? count - (backs - 1) : 1
            let back = CardSprite(
                uid: nil, node: CardView.back(size: cardSize), look: "", pose: CardPose(position: .zero, alpha: 0),
                inHand: false)
            back.legs = [
                CardLeg(
                    target: .place(.discard, rotation: 0, scale: pileScale, alpha: 1, glow: 0),
                    duration: 0, delay: start + Double(index) * Timing.reshuffleStagger),
                CardLeg(
                    target: .place(.draw, rotation: 0, scale: pileScale, alpha: 1, glow: 0),
                    duration: Timing.reshuffle, lift: 90, departs: .discard(-weight), arrives: .draw(weight)),
            ]
            back.waitUntil = waits
            back.dealt = true
            add(back)
        }
        return Timing.reshuffle + Double(backs) * Timing.reshuffleStagger
    }

    /// Settles the pile counts that a card's unflown legs still owe, before
    /// its flight is replaced: a card discarded before it reached the hand.
    private func finishCounts(_ sprite: CardSprite) {
        for (index, leg) in sprite.legs.enumerated() {
            if index > 0 || sprite.legFrom == nil { apply(leg.departs) }
            apply(leg.arrives)
        }
        sprite.arrived = true
        sprite.waitUntil = nil
    }

    /// The last leg for a card that left the hand, to where `deck` has it.
    /// After a reshuffle, a card now in the draw pile or the hand went to
    /// the discard pile first.
    private func leg(to deck: Deck, uid: Int, reshuffled: Bool) -> CardLeg {
        let backAgain = reshuffled && (deck.drawPile + deck.hand.map(\.uid)).contains(uid)
        if backAgain || deck.discardPile.contains(uid) {
            discardPile.offset -= 1
            return CardLeg(
                target: .place(.discard, rotation: 0, scale: pileScale, alpha: 1, glow: 0),
                duration: Timing.toPile, lift: 70, arrives: .discard(1))
        }
        if deck.drawPile.contains(uid) {
            drawPile.offset -= 1
            return CardLeg(
                target: .place(.draw, rotation: 0, scale: pileScale, alpha: 1, glow: 0),
                duration: Timing.toPile, lift: 70, arrives: .draw(1))
        }
        if deck.running.contains(uid) {
            return CardLeg(
                target: .place(.running, rotation: 0, scale: 0.2, alpha: 0, glow: 1), duration: Timing.toPile,
                lift: 40, ease: .in)
        }
        return CardLeg(target: .dissolve, duration: Timing.dissolve, ease: .out)
    }

}

// MARK: - Cues

extension HandLayer {
    /// Lets the cards drawn by the last action go, `delay` seconds from now.
    /// Returns how long until the last one lands.
    @discardableResult
    func deal(at delay: Double) -> Double {
        let dealt = sprites.filter { $0.dealt && $0.waitUntil != nil }
        guard !dealt.isEmpty else { return 0 }
        var end = 0.0
        for sprite in dealt {
            sprite.waitUntil = nil
            sprite.legBegan = nil
            if var first = sprite.legs.first {
                // The backs of a reshuffle first, then the cards one by one.
                first.delay = delay + first.delay
                sprite.legs[0] = first
                end = max(end, first.delay + sprite.legs.dropFirst().reduce(0) { $0 + $1.delay + $1.duration })
            }
        }
        return end
    }

    /// Flies the card just played at `point`, `start` seconds from now: it
    /// gathers itself (`windUp`), snaps at the point (`flight`), hangs there
    /// white-hot (`hold`), then goes to its pile. With `drop`, `point` is the
    /// discard pile, and it lands there. Returns false when no played card
    /// waits.
    @discardableResult
    func strike(at point: Vector2, start: Double, windUp: Double, flight: Double, hold: Double, drop: Bool) -> Bool {
        guard let sprite = sprites.first(where: { $0.played && $0.waitUntil != nil }) else { return false }
        sprite.waitUntil = nil
        sprite.legBegan = nil
        sprite.legFrom = nil
        let local = point - root.getGlobalPosition()
        let destination = sprite.legs.last ?? CardLeg(target: .dissolve, duration: Timing.dissolve)
        let tilt: Float = local.x < sprite.pose.position.x ? -0.25 : 0.25
        var legs = [
            CardLeg(target: .grow(1.12, glow: 1), duration: windUp, delay: start, ease: .out),
            CardLeg(
                target: .point(local, rotation: tilt, scale: drop ? pileScale : 0.25, alpha: 1, glow: 1),
                duration: flight, ease: .in, arrives: drop ? destination.arrives : nil),
        ]
        if !drop {
            legs.append(CardLeg(target: .grow(1, glow: 2), duration: hold))
            var after = destination
            after.delay = 0.05
            legs.append(after)
        }
        sprite.legs = legs
        return true
    }

    /// The card at hand position `index` shakes and flushes red: it cannot
    /// run. Returns the top of the card, for a word above it.
    @discardableResult
    func refuse(_ index: Int) -> Vector2? {
        guard hand.indices.contains(index), let sprite = sprite(hand[index]) else { return nil }
        sprite.shake = Timing.shake
        sprite.flush = 1
        let top = sprite.pose.position - Vector2(x: 0, y: cardSize.y * sprite.pose.scale / 2)
        return top + root.getGlobalPosition()
    }

    /// Where the card at hand position `index` is, in global coordinates.
    func globalRect(_ index: Int) -> Rect2? {
        guard hand.indices.contains(index), let sprite = sprite(hand[index]) else { return nil }
        let size = cardSize.times(sprite.pose.scale)
        return Rect2(position: sprite.pose.position - size.times(0.5) + root.getGlobalPosition(), size: size)
    }

}

// MARK: - Each frame

extension HandLayer {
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
            if sprite.flush > 0 { sprite.flush = max(0, sprite.flush - Float(delta) * 3) }
            if let until = sprite.waitUntil {
                guard clock >= until else {
                    sprite.draw(offset: 0)
                    continue
                }
                sprite.waitUntil = nil
            }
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
        let ready = mouse.y < playLine
        pose.glow += ((ready ? 0.6 : 0) - pose.glow) * follow
        pose.alpha = 1
        sprite.pose = pose
    }

    private func apply(_ event: PileEvent?) {
        switch event {
        case .draw(let change): drawPile.change(by: change)
        case .discard(let change): discardPile.change(by: change)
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
        if sprite.played { return 350 }
        if !sprite.inHand { return 300 }
        if sprite.uid == hovered { return 200 }
        if !sprite.legs.isEmpty { return 100 + sprite.order }
        return position(sprite)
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
                case .running: anchors?.running
                }
            let area = rect(of: control)
            var center = area.position + area.size.times(0.5)
            if place == .stage { center.y = min(center.y, handRect.position.y - cardSize.y * 0.75) }
            return CardPose(position: center, rotation: rotation, scale: scale, alpha: alpha, glow: glow)
        case .point(let point, let rotation, let scale, let alpha, let glow):
            return CardPose(position: point, rotation: rotation, scale: scale, alpha: alpha, glow: glow)
        case .grow(let factor, let glow):
            var pose = from
            pose.scale *= factor
            pose.glow = glow
            return pose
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
    private func slotPose(for uid: Int?) -> CardPose {
        let placed = hand.filter { uid in sprite(uid)?.isPlaced ?? false }
        let area = handRect
        guard let uid, let index = placed.firstIndex(of: uid) ?? hand.firstIndex(of: uid) else {
            return CardPose(position: area.position + area.size.times(0.5))
        }
        let count = max(placed.count, 1)
        let width = cardSize.x * Fan.restScale
        let height = cardSize.y * Fan.restScale
        let step = count > 1 ? min(width * 0.94, (area.size.x - width) / Float(count - 1)) : 0
        let offset = Float(index) - Float(count - 1) / 2
        let tilt = min(Fan.maxTilt, count > 1 ? Fan.totalTilt / Float(count - 1) : 0)
        var position = Vector2(
            x: area.position.x + area.size.x / 2 + offset * step,
            y: area.position.y + area.size.y - height / 2 + abs(offset) * abs(offset) * 2.5)
        var pose = CardPose(position: position, rotation: offset * tilt, scale: Fan.restScale)
        if let hovered, let hoveredIndex = placed.firstIndex(of: hovered) {
            if hovered == uid {
                let tall = cardSize.y * Fan.hoverScale
                position.y = area.position.y + area.size.y - tall / 2 - 2
                pose = CardPose(position: position, rotation: 0, scale: Fan.hoverScale, glow: 0.2)
            } else {
                let room = max(0, width * (Fan.hoverScale + 1) / 2 + 8 - step)
                let distance = Float(index - hoveredIndex)
                pose.position.x += (distance > 0 ? room : -room) / abs(distance).squareRoot()
            }
        }
        return pose
    }

}

// MARK: - The mouse

extension HandLayer {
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
        let release = current.dragging ? mouse.y < playLine : hit(mouse) == current.uid
        if release, let index = hand.firstIndex(of: current.uid) { play(index) }
        return true
    }

    /// The card under `point`: the hovered one first, so that it does not
    /// flicker, then the one drawn on top.
    private func hit(_ point: Vector2) -> Int? {
        let placed = sprites.filter { $0.inHand && $0.legs.isEmpty && !$0.held && $0.waitUntil == nil }
        if let hovered, let sprite = placed.first(where: { $0.uid == hovered }), sprite.contains(point) {
            return hovered
        }
        let onTop = placed.sorted { position($0) > position($1) }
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

    /// Takes the layer out of the screen it was in, to put it in the next.
    func detach() {
        root.getParent()?.removeChild(node: root)
    }

    // MARK: - Helpers

    /// The card in the hand with this `uid` (a copy of it can still be on
    /// its way to a pile).
    private func sprite(_ uid: Int) -> CardSprite? {
        sprites.first { $0.uid == uid && $0.inHand }
    }

    /// The card's place in the hand, left to right; 0 for a card back.
    private func position(_ sprite: CardSprite) -> Int {
        sprite.uid.flatMap { hand.firstIndex(of: $0) } ?? 0
    }

    private func add(_ sprite: CardSprite) {
        sprites.append(sprite)
        root.addChild(node: sprite.node)
        sprite.node.setSize(cardSize)
        sprite.draw(offset: 0)
    }
}
