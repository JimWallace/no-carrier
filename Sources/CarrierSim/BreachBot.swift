public import CarrierCore

/// A breach player with a stopping rule (addendum 04). It runs the program
/// that reaches deepest, quietest first; scans when a program in hand
/// depends on something hidden; drops programs that cannot work here; and
/// jacks out when its rule says so.
public struct BreachBot: Sendable {
    /// When to stop.
    public enum Policy: Sendable, Equatable, CustomStringConvertible {
        /// Jacks out as soon as the chain reaches this depth.
        case stopAt(Int)
        /// Goes for the bottom of the chain, but jacks out once the alarm
        /// reaches this percent with something worth taking.
        case nerve(percent: Int)
        /// Never jacks out.
        case reckless

        public var description: String {
            switch self {
            case .stopAt(let depth): "STOP AT DEPTH \(depth)"
            case .nerve(let percent): "ROOT UNLESS ALARM \(percent)%"
            case .reckless: "NEVER STOP"
            }
        }
    }

    public let engine: BreachEngine
    public let policy: Policy

    public init(engine: BreachEngine, policy: Policy) {
        self.engine = engine
        self.policy = policy
    }

    public func next(_ state: BreachState) -> BreachAction {
        let depth = engine.depth(state)
        let content = engine.content
        switch policy {
        case .stopAt(let target) where depth >= target:
            return .jackOut
        case .nerve(let percent) where depth >= 1 && state.alarm * 100 >= percent * content.alarm.max:
            return .jackOut
        default:
            break
        }
        let playable = state.hand.indices.filter { engine.rejection(of: .play(handIndex: $0), in: state) == nil }
        // Scan first when a program in hand depends on something hidden.
        let gamble = state.hand.contains { instance in
            guard let card = content.card(instance.cardID) else { return false }
            return (card.neededTags + card.oneOfTags).contains { engine.status($0, in: state) == .unknown }
        }
        if gamble, let scan = playable.first(where: { content.card(state.hand[$0].cardID)?.isReveal ?? false }) {
            return .play(handIndex: scan)
        }
        let best = playable.filter { !(content.card(state.hand[$0].cardID)?.isReveal ?? false) }.max { left, right in
            score(state.hand[left], in: state) < score(state.hand[right], in: state)
        }
        if let best { return .play(handIndex: best) }
        // A program that can never work here only clogs the hand.
        let dead = state.hand.indices.first { index in
            guard let card = content.card(state.hand[index].cardID) else { return false }
            return engine.refusal(card, in: state) == .wrongSystem
                || (card.isReveal && engine.refusal(card, in: state) == .nothingToGain)
        }
        if let dead, engine.rejection(of: .drop(handIndex: dead), in: state) == nil {
            return .drop(handIndex: dead)
        }
        // Nothing runs: cycle the program whose access is furthest off, so
        // the next turn draws something that can.
        let waiting = state.hand.indices.max { left, right in
            reach(state.hand[left]) < reach(state.hand[right])
        }
        if playable.isEmpty, let waiting, engine.rejection(of: .drop(handIndex: waiting), in: state) == nil {
            return .drop(handIndex: waiting)
        }
        return .endTurn
    }

    /// How deep the access is that a program needs: the further off, the
    /// sooner it is dropped when nothing runs.
    private func reach(_ instance: CardInstance) -> Int {
        guard let card = engine.content.card(instance.cardID) else { return 0 }
        return card.needed.compactMap { engine.content.accessDefinition($0)?.depth }.max() ?? 0
    }

    /// Deeper access first; among equals, the quieter.
    private func score(_ instance: CardInstance, in state: BreachState) -> Int {
        guard let card = engine.content.card(instance.cardID) else { return 0 }
        let depth = card.given.compactMap { engine.content.accessDefinition($0)?.depth }.max() ?? 0
        return depth * 100 - card.loud
    }
}
