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
    /// and what is left of its deck.
    public func sysopSpecs(_ state: BreachState) -> [BreachSpec] {
        guard let board = state.board, let rig = content.regions?.sysopRig(state.server.roleID) else { return [] }
        return [
            BreachSpec(label: "CPU", value: rig.cpu, effect: "ENERGY \(board.sysopEnergy) OF \(rig.maxEnergy)"),
            BreachSpec(
                label: "HAND", value: "\(board.sysopHand.count) CARDS", effect: "DRAWS \(rig.drawPerTurn) A TURN"),
            BreachSpec(label: "DECK", value: "\(board.sysopDeck.count) LEFT"),
        ]
    }
}
