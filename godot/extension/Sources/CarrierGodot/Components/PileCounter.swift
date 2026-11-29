import Foundation
import SwiftGodot

/// A pile beside the hand in a fight, as `HandLayer` draws it: a card back
/// with the count under it. The count changes as each card leaves or lands,
/// and the number jumps when it does.
final class PileCounter {
    let node: Control
    private let count: Label
    private let back: Control
    private let name: Label
    private let cardSize: Vector2
    /// The count in the state.
    var actual = 0
    /// Cards still in flight: shown in the pile until they leave it, and
    /// left out until they land.
    var offset = 0
    private var shown = 0
    private var pulse: Float = 0

    /// The size of the back, as a fraction of a card: the scale of a card
    /// that leaves or reaches the pile.
    static let scale: Float = 0.3

    init(_ title: String, cardSize: Vector2) {
        self.cardSize = cardSize
        node = Control()
        node.mouseFilter = .ignore
        back = CardView.back(size: cardSize, caption: false)
        back.mouseFilter = .ignore
        back.setSize(cardSize)
        back.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        back.scale = Vector2(x: Self.scale, y: Self.scale)
        node.addChild(node: back)
        name = Phosphor.label(title, size: 13)
        name.horizontalAlignment = .center
        node.addChild(node: name)
        count = Phosphor.label("0", color: Phosphor.bright, size: 28)
        count.horizontalAlignment = .center
        node.addChild(node: count)
    }

    func change(by amount: Int) {
        offset += amount
        pulse = 1
    }

    /// Fits the pile to `rect` and eases the jump of the number.
    func place(in rect: Rect2, delta: Double) {
        node.setPosition(rect.position)
        node.setSize(rect.size)
        let center = rect.size.times(0.5)
        let tall = cardSize.y * Self.scale
        back.setPosition(center - cardSize.times(0.5))
        name.setPosition(Vector2(x: 0, y: center.y - tall / 2 - 22))
        name.setSize(Vector2(x: rect.size.x, y: 18))
        count.setPosition(Vector2(x: 0, y: center.y + tall / 2 + 2))
        count.setSize(Vector2(x: rect.size.x, y: 34))
        back.modulate = Color(r: 1, g: 1, b: 1, a: max(0, actual + offset) > 0 ? 1 : 0.25)
        let value = max(0, actual + offset)
        if value != shown {
            shown = value
            count.text = "\(value)"
        }
        pulse = max(0, pulse - Float(delta) * 5)
        count.pivotOffsetRatio = Vector2(x: 0.5, y: 0.5)
        let scale = 1 + pulse * 0.35
        count.scale = Vector2(x: scale, y: scale)
    }
}
