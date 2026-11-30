/// The two rig panels in the region breach: yours on the left, the
/// sysop's on the right, mirroring it. Words only: no rule reads them.
extension BreachEngine {
    /// Your rig as the region breach plays it: each part of your machine,
    /// with what it does here (the CPU your energy, the cache your draw,
    /// the disk your deck). Parts that set no number here only explain.
    public func rigSpecs(for state: BreachState) -> [BreachSpec] {
        guard state.board != nil, let contest = content.regions else { return rigSpecs() }
        return content.rig.parts.map { part in
            let effect: String
            switch part.sets {
            case .energy:
                let extra = state.energy - contest.maxEnergy
                effect =
                    extra > 0
                    ? "ENERGY \(state.energy) (\(contest.maxEnergy) +\(extra))"
                    : "ENERGY \(state.energy) OF \(contest.maxEnergy)"
            case .handSize: effect = "DRAWS \(contest.drawPerTurn) A TURN"
            case .deck: effect = "DECK \(state.drawPile.count) LEFT"
            case .ram, nil: effect = ""
            }
            return BreachSpec(label: part.slot, value: part.name, effect: effect)
        }
    }

    /// The sysop's rig, mirroring yours part for part: its CPU and energy,
    /// its cache and hand, its disk and deck. A part not yet learned shows
    /// nothing (`??`); the parts that only explain show once its CPU is
    /// known.
    public func sysopSpecs(_ state: BreachState) -> [BreachSpec] {
        guard let board = state.board, let rig = content.regions?.sysopRig(state.server.roleID) else { return [] }
        let known = board.knownSpecs
        return rig.parts.map { part in
            let spec = BreachIntel.Spec(part.sets)
            guard known.contains(spec ?? .energy) else { return BreachSpec(label: part.slot, value: nil, effect: "") }
            let effect: String
            switch part.sets {
            case .energy:
                let extra = board.sysopEnergy - rig.maxEnergy
                effect =
                    extra > 0
                    ? "ENERGY \(board.sysopEnergy) (\(rig.maxEnergy) +\(extra))"
                    : "ENERGY \(board.sysopEnergy) OF \(rig.maxEnergy)"
            case .handSize: effect = "HAND \(board.sysopHand.count), DRAWS \(rig.drawPerTurn)"
            case .deck: effect = "DECK \(board.sysopDeck.count) LEFT"
            case .ram, nil: effect = ""
            }
            return BreachSpec(label: part.slot, value: part.name, effect: effect)
        }
    }

    /// The sysop's hand by card, once its cache is known (ACCOUNTS shows
    /// it); nil before. The moves it has shown are left out: they show on
    /// their regions.
    public func sysopHand(_ state: BreachState) -> [String]? {
        guard let board = state.board, board.knownSpecs.contains(.hand) else { return nil }
        let shown = Set(board.sysopNext.map(\.card.uid))
        return board.sysopHand.filter { !shown.contains($0.uid) }.map { instance in
            content.regions?.sysopCard(instance.cardID)?.telegraph ?? instance.cardID.uppercased()
        }
    }

    /// The panel slot that shows `spec` on the sysop's rig: CPU, CACHE or
    /// DISK.
    func sysopSlot(for spec: BreachIntel.Spec, in state: BreachState) -> String? {
        content.regions?.sysopRig(state.server.roleID)?.parts.first { BreachIntel.Spec($0.sets) == spec }?.slot
    }

    /// The sysop's traits as its panel shows them: found ones with what they
    /// do, the rest as unknown.
    public func sysopTraitLines(_ state: BreachState) -> [(name: String, text: String?)] {
        guard let board = state.board else { return [] }
        return board.traits.map { id in
            guard board.knownTraits.contains(id), let trait = content.regions?.trait(id) else {
                return ("?? UNKNOWN TRAIT", nil)
            }
            return (trait.name, trait.text)
        }
    }
}

extension BreachIntel.Spec {
    /// The intel spec a rig part's number belongs to, if any.
    init?(_ stat: BreachRigStat?) {
        switch stat {
        case .energy: self = .energy
        case .handSize: self = .hand
        case .deck: self = .deck
        case .ram, nil: return nil
        }
    }
}
