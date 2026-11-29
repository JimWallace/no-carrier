import CarrierCore
import SwiftGodot

/// One card that `HandLayer` draws: in the hand, held by the mouse, or in
/// flight between the hand, the stage and the piles.
final class CardSprite {
    let uid: Int
    let cardID: String
    /// The face (or the back) on the screen.
    private(set) var node: Control
    private(set) var refusal: RejectReason?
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
    /// Seconds of shaking left, for a card that cannot run.
    var shake: Double = 0

    init(uid: Int, cardID: String, node: Control, refusal: RejectReason?, pose: CardPose, inHand: Bool) {
        self.uid = uid
        self.cardID = cardID
        self.node = node
        self.refusal = refusal
        self.pose = pose
        self.inHand = inHand
        Self.ignoreMouse(node)
    }

    /// Whether the card sits in the fan: in the hand and not waiting to set
    /// off from a pile.
    var isPlaced: Bool { inHand && arrived }

    /// Swaps the face, for a card whose refusal changed.
    func replace(face: Control, refusal: RejectReason?) {
        Self.ignoreMouse(face)
        if let parent = node.getParent() {
            let index = node.getIndex()
            parent.removeChild(node: node)
            parent.addChild(node: face)
            parent.moveChild(childNode: face, toIndex: index)
        }
        node.queueFree()
        node = face
        self.refusal = refusal
    }

    /// Puts the face where the pose says. `offset` is a shake.
    func draw(offset: Float) {
        let size = node.getSize()
        node.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        node.setPosition(pose.position - size.times(0.5) + Vector2(x: offset, y: 0))
        node.rotation = Double(pose.rotation)
        node.scale = Vector2(x: pose.scale, y: pose.scale)
        let light = 1 + pose.glow * 0.7
        let dim: Float = inHand && refusal != nil && !held ? 0.8 : 1
        node.modulate = Color(r: light * dim, g: light * dim, b: light * dim, a: max(0, min(1, pose.alpha)))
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
