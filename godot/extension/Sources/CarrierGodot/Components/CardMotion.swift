import SwiftGodot

/// Where a card is and how it looks: the pieces that `HandLayer` eases
/// between. `position` is the card's center.
struct CardPose {
    var position: Vector2
    var rotation: Float = 0
    var scale: Float = 1
    var alpha: Float = 1
    /// How much brighter than its colors the card draws, 0 to 1.
    var glow: Float = 0

    func lerp(to other: Self, _ weight: Float) -> Self {
        Self(
            position: position + (other.position - position).times(weight),
            rotation: rotation + (other.rotation - rotation) * weight,
            scale: scale + (other.scale - scale) * weight,
            alpha: alpha + (other.alpha - alpha) * weight,
            glow: glow + (other.glow - glow) * weight)
    }

    func distance(to other: Self) -> Float {
        let moved = Float((other.position - position).length())
        let turned: Float = abs(other.rotation - rotation)
        let changed: Float = abs(other.scale - scale) + abs(other.alpha - alpha) + abs(other.glow - glow)
        return moved + (turned + changed) * 100
    }
}

/// The places in a fight that a card flies to or from.
enum CardPlace {
    case draw
    case discard
    case stage
    case running
}

/// Where one leg of a flight ends.
enum CardTarget {
    /// The card's place in the hand, which moves while the card flies.
    case slot
    /// A place on the screen, read each frame, with the card's look there.
    case place(CardPlace, rotation: Float, scale: Float, alpha: Float, glow: Float)
    /// A point in the layer, with the card's look there.
    case point(Vector2, rotation: Float, scale: Float, alpha: Float, glow: Float)
    /// Where the card is when the leg sets off, scaled by `factor`, with
    /// this glow: a card that gathers itself, or hangs on its target.
    case grow(Float, glow: Float)
    /// Where the card is now, grown and faded out: a card that is used up.
    case dissolve
}

/// A pile count that changes when a card leaves or reaches the pile.
enum PileEvent {
    case draw(Int)
    case discard(Int)
}

/// The easing curve of one leg.
enum CardEase {
    case out
    case inOut
    case `in`
    /// Overshoots a little and settles, for a card landing in the hand.
    case outBack

    func apply(_ t: Float) -> Float {
        switch self {
        case .out:
            let u = 1 - t
            return 1 - u * u * u
        case .in:
            return t * t * t
        case .inOut:
            let u = -2 * t + 2
            return t < 0.5 ? 4 * t * t * t : 1 - u * u * u / 2
        case .outBack:
            let c1: Float = 1.4
            let u = t - 1
            return 1 + (c1 + 1) * u * u * u + c1 * u * u
        }
    }
}

/// One leg of a card's flight: it waits `delay` seconds where it is, then
/// moves to `target` in `duration` seconds, rising `lift` pixels at the
/// middle of the arc.
struct CardLeg {
    var target: CardTarget
    var duration: Double
    var delay: Double = 0
    var lift: Float = 0
    var ease: CardEase = .inOut
    /// What a pile count does as the card sets off, and as it lands.
    var departs: PileEvent?
    var arrives: PileEvent?
}

extension Vector2 {
    /// The vector times `factor`, in Swift: SwiftGodot's `*` takes a
    /// `Double` and calls into Godot.
    func times(_ factor: Float) -> Self {
        Self(x: x * factor, y: y * factor)
    }
}
