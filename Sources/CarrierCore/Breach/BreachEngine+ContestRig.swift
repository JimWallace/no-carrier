/// The two rig panels in the region breach: yours on the left, the
/// sysop's on the right, mirroring it. Words only: no rule reads them.
extension BreachEngine {
    /// Your rig as the region breach plays it: the parts that set a number,
    /// with the numbers this mode uses.
    public func rigSpecs(for state: BreachState) -> [BreachSpec] {
        guard state.board != nil, let contest = content.regions else { return rigSpecs() }
        return content.rig.parts.compactMap { part in
            switch part.sets {
            case .energy:
                return BreachSpec(
                    label: part.slot, value: part.name, effect: "ENERGY \(state.energy) OF \(contest.maxEnergy)")
            case .handSize:
                return BreachSpec(label: part.slot, value: part.name, effect: "DRAW \(contest.drawPerTurn)")
            case .ram, nil:
                return nil
            }
        }
    }

    /// The sysop's rig, mirroring yours: its machine and energy, its hand
    /// and what is left of its deck; `??` for what is not yet learned.
    public func sysopSpecs(_ state: BreachState) -> [BreachSpec] {
        guard let board = state.board, let rig = content.regions?.sysopRig(state.server.roleID) else { return [] }
        let known = board.knownSpecs
        return [
            BreachSpec(
                label: BreachIntel.Spec.energy.label, value: rig.cpu,
                effect: known.contains(.energy) ? "ENERGY \(board.sysopEnergy) OF \(rig.maxEnergy)" : "ENERGY ??"),
            BreachSpec(
                label: BreachIntel.Spec.hand.label,
                value: known.contains(.hand) ? "\(board.sysopHand.count) CARDS" : "??",
                effect: known.contains(.hand) ? "DRAWS \(rig.drawPerTurn) A TURN" : ""),
            BreachSpec(
                label: BreachIntel.Spec.deck.label,
                value: known.contains(.deck) ? "\(board.sysopDeck.count) LEFT" : "??"
            ),
        ]
    }

    /// The sysop's traits as its panel shows them: found ones with what they
    /// do, the rest as unknown.
    public func sysopTraitLines(_ state: BreachState) -> [(name: String, text: String?)] {
        guard let board = state.board else { return [] }
        return board.traits.map { id in
            guard board.knownTraits.contains(id), let trait = content.regions?.trait(id) else {
                return ("?? UNKNOWN", nil)
            }
            return (trait.name, trait.text)
        }
    }
}

extension BreachIntel.Spec {
    /// The sysop panel line it fills.
    public var label: String {
        switch self {
        case .energy: "CPU"
        case .hand: "HAND"
        case .deck: "DECK"
        }
    }
}
