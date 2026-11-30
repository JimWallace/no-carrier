/// The sysop's hidden rig (addendum 05, §4): its traits and its numbers,
/// found by firing, by holding regions, or by recon cards.
extension BreachEngine {
    /// A trait the sysop has, known or not, with operation `op`.
    func activeTrait(_ op: BreachSysopTrait.Operation, in state: BreachState) -> BreachSysopTrait? {
        state.board?.traits.compactMap { content.regions?.trait($0) }.first { $0.op == op }
    }

    /// A trait fired: found now if it was hidden.
    func fire(_ trait: BreachSysopTrait, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard var board = state.board else { return }
        if board.knownTraits.contains(trait.id) {
            events.append(.traitFired(name: trait.name))
        } else {
            board.knownTraits.append(trait.id)
            state.board = board
            events.append(.traitFound(name: trait.name, text: trait.text, how: "IT FIRED"))
        }
    }

    /// Reveals up to `count` hidden traits, in the order they were drawn.
    func reveal(traits count: Int, how: String, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard var board = state.board else { return }
        let hidden = board.traits.filter { !board.knownTraits.contains($0) }
        for id in hidden.prefix(count) {
            guard let trait = content.regions?.trait(id) else { continue }
            board.knownTraits.append(id)
            events.append(.traitFound(name: trait.name, text: trait.text, how: how))
        }
        state.board = board
    }

    /// Learns rig numbers not yet known.
    func learn(_ specs: [BreachIntel.Spec], _ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard var board = state.board else { return }
        let new = specs.filter { !board.knownSpecs.contains($0) }
        guard !new.isEmpty else { return }
        board.knownSpecs += new
        state.board = board
        let slots = new.compactMap { sysopSlot(for: $0, in: state) }
        let lines = sysopSpecs(state).filter { slots.contains($0.label) }
        events.append(
            .rigLearned(
                lines.map { line in
                    ([line.label] + [line.value ?? "", line.effect].filter { !$0.isEmpty }).joined(separator: " ")
                }))
    }

    /// Each region held for the first time gives its intel.
    func scout(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard let board = state.board, let contest = content.regions else { return }
        for index in board.regions.indices where !(state.board?.scouted[safe: index] ?? true) && holds(index, in: state)
        {
            state.board?.scouted[index] = true
            guard let intel = contest.intel.first(where: { $0.region == board.regions[index].name }) else { continue }
            learn(intel.reveals, &state, &events)
            reveal(traits: intel.traits, how: "FROM \(board.regions[index].name)", &state, &events)
        }
    }

    func addTraitICE(
        _ trait: BreachSysopTrait, region: Int, _ state: inout BreachState, _ events: inout [BreachEvent]
    ) {
        guard var board = state.board, board.regions[region].ice.count < content.regions?.slots ?? 0 else { return }
        let uid = board.nextUID
        board.nextUID += 1
        let power = trait.amount ?? 0
        board.regions[region].ice.append(
            BreachUnit(uid: uid, cardID: trait.id, power: power, hidden: false, stolen: false))
        state.board = board
        fire(trait, &state, &events)
        events.append(.iceUp(uid: uid, card: trait.name, region: board.regions[region].name, power: power))
        firePowers(.onSysopPlay, in: region, &state, &events)
    }

    /// BACKUP TAPES: once, the first region you hold gets ICE.
    func backupTapes(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard let trait = activeTrait(.backupTapes, in: state), let board = state.board, !board.backupUsed,
            let region = board.regions.indices.first(where: { holds($0, in: state) })
        else { return }
        state.board?.backupUsed = true
        addTraitICE(trait, region: region, &state, &events)
    }

    /// AUTO-PATCH: every few turns, your weakest program in its region dies.
    func autoPatch(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard let trait = activeTrait(.autoPatch, in: state), let every = trait.amount, every > 0,
            state.turn.isMultiple(of: every), var board = state.board,
            let region = board.regions.firstIndex(where: { $0.name == trait.region })
        else { return }
        let programs = board.regions[region].programs
        guard !programs.contains(where: { ability(of: $0)?.op == .protect }),
            let weakest = programs.indices.min(by: { programs[$0].power < programs[$1].power })
        else { return }
        let gone = board.regions[region].programs.remove(at: weakest)
        state.board = board
        fire(trait, &state, &events)
        events.append(.programDeleted(uid: gone.uid, name: sysopName(gone), region: board.regions[region].name))
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
