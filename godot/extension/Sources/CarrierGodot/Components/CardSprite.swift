import SwiftGodot

/// One card that `HandLayer` draws: in the hand, held by the mouse, or in
/// flight between the hand, the stage and the piles.
final class CardSprite {
    /// The card's `uid` in its deck; nil for a card back crossing between
    /// the piles.
    let uid: Int?
    /// The face (or the back) on the screen.
    private(set) var node: Control
    /// What the face shows, so that a change draws it again.
    private(set) var look: String
    var pose: CardPose
    /// The legs still to fly, first one next.
    var legs: [CardLeg] = []
    /// When the first leg began waiting, on the layer's clock.
    var legBegan: Double?
    /// Where the first leg set off from, once it moves.
    var legFrom: CardPose?
    var inHand: Bool
    var held = false
    /// False for a card drawn this action until it sets off from the pile:
    /// the fan does not make room for it before then.
    var arrived = true
    /// The card the last action played.
    var played = false
    /// A card drawn (or a back shuffled) by the last action.
    var dealt = false
    /// Waits for a cue (`HandLayer.deal`, `HandLayer.strike`) until this
    /// time on the layer's clock, then goes anyway.
    var waitUntil: Double?
    /// The order it was drawn in, for drawing it over the cards before.
    var order = 0
    /// Seconds of shaking left, for a card that cannot run.
    var shake: Double = 0
    /// How red the card is, 0 to 1, fading: it cannot run.
    var flush: Float = 0

    init(uid: Int?, node: Control, look: String, pose: CardPose, inHand: Bool) {
        self.uid = uid
        self.node = node
        self.look = look
        self.pose = pose
        self.inHand = inHand
        Self.ignoreMouse(node)
    }

    /// Whether the card sits in the fan: in the hand and not waiting to set
    /// off from a pile.
    var isPlaced: Bool { inHand && arrived }

    /// Swaps the face, for a card whose look changed.
    func replace(face: Control, look: String) {
        Self.ignoreMouse(face)
        if let parent = node.getParent() {
            let index = node.getIndex()
            parent.removeChild(node: node)
            parent.addChild(node: face)
            parent.moveChild(childNode: face, toIndex: index)
            face.setSize(node.getSize())
        }
        node.queueFree()
        node = face
        self.look = look
    }

    /// Puts the face where the pose says. `offset` is a shake.
    func draw(offset: Float) {
        let size = node.getSize()
        node.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        node.setPosition(pose.position - size.times(0.5) + Vector2(x: offset, y: 0))
        node.rotation = Double(pose.rotation)
        node.scale = Vector2(x: pose.scale, y: pose.scale)
        let light = 1 + pose.glow * 0.7
        let red = 1 + flush * 1.2
        let cool = 1 - flush * 0.4
        node.modulate = Color(r: light * red, g: light * cool, b: light * cool, a: max(0, min(1, pose.alpha)))
    }

    /// Whether `point` (in the layer) is on the card as it is drawn now.
    func contains(_ point: Vector2) -> Bool {
        let size = node.getSize()
        let local = (point - pose.position).rotated(angle: Double(-pose.rotation)).times(1 / pose.scale)
        return abs(local.x) <= size.x / 2 && abs(local.y) <= size.y / 2
    }

    /// Lets the mouse pass through the card: `HandLayer` reads the mouse
    /// itself, because a turned card's rectangle is not where it is drawn.
    private static func ignoreMouse(_ control: Control) {
        control.mouseFilter = .ignore
        for child in control.getChildren() {
            if let child = child as? Control { ignoreMouse(child) }
        }
    }
}
