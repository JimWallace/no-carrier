/// What playing one card would do right now, worked out by playing it on a
/// copy of the state: every modifier and carry-over included, and the
/// weakness or resistance once PROBE has shown it. Before that the copy has
/// no tags, so the preview gives nothing away.
/// A hand shows it as `AUTH 18>8`, so the player sees the result before
/// choosing. The copy is thrown away, so it changes nothing.
public struct PlayPreview: Sendable, Equatable {
    /// A layer whose HP the play would change, before and after.
    public struct LayerChange: Sendable, Equatable {
        public let kind: LayerKind
        public let before: Int
        public let after: Int
    }

    public let layers: [LayerChange]

    /// `FW 4>0 AUTH 18>14`, or nil when no layer would change.
    public var label: String? {
        guard !layers.isEmpty else { return nil }
        return layers.map { "\($0.kind.shortLabel) \($0.before)>\($0.after)" }.joined(separator: " ")
    }
}

extension Engine {
    /// What playing the card at `handIndex` would do, or nil when it cannot
    /// be played.
    public func preview(playing handIndex: Int, in state: GameState) -> PlayPreview? {
        guard rejection(forPlaying: handIndex, in: state.fight, rules: state.rules) == nil else { return nil }
        var copy = state
        if !copy.fight.revealed {
            copy.fight.machine.weak = []
            copy.fight.machine.resist = []
        }
        let (next, _) = apply(.play(handIndex: handIndex), to: copy)
        let changes = zip(state.fight.machine.layers, next.fight.machine.layers).compactMap { before, after in
            before.hp == after.hp
                ? nil : PlayPreview.LayerChange(kind: before.kind, before: before.hp, after: after.hp)
        }
        return PlayPreview(layers: changes)
    }
}
