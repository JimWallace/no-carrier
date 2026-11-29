extension CardDefinition {
    /// The card as `flags` let it work. The effects and the port rule of a
    /// mechanic that is off are dropped, so a card's words never promise
    /// what the rules will not do. A frontend shows this copy; the engine
    /// reads the flags itself.
    public func under(_ flags: FlagSet) -> Self {
        var copy = self
        copy.effects = effects.compactMap { $0.under(flags) }
        copy.endOfTurnInHand = endOfTurnInHand.compactMap { $0.under(flags) }
        if !flags[.services] { copy.needsOpenPort = false }
        return copy
    }
}

extension Effect {
    /// The effect under `flags`, or nil when its mechanic is off.
    func under(_ flags: FlagSet) -> Self? {
        switch self {
        case .status: flags[.machineStatus] ? self : nil
        case .takeAccount: flags[.accounts] ? self : nil
        case .ifLayer(let layer, let then, let otherwise):
            .ifLayer(
                layer: layer, then: then.compactMap { $0.under(flags) },
                otherwise: otherwise.compactMap { $0.under(flags) })
        default: self
        }
    }
}
