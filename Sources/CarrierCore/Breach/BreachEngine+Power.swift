/// The `power` ability in the region breach: power for a card, its
/// neighbours or the sysop's cards, now and then or while it stands. Its
/// trigger, target and scale combine, so one rule makes many cards.
extension BreachEngine {
    /// How many times a `power` ability counts its amount, for the card
    /// `uid` in `region`.
    func powerCount(_ ability: BreachAbility, uid: Int, region: Int, in state: BreachState) -> Int {
        guard let here = state.board?.regions[safe: region] else { return 0 }
        let others = here.programs.count { $0.uid != uid }
        switch ability.scale {
        case nil: return 1
        case .yourCard: return others
        case .sysopCard: return here.ice.count
        case .anyCard: return others + here.ice.count
        case .regionHeld: return heldRegions(state).count
        }
    }

    /// What ONGOING `power` abilities in its region add to `unit`, its own
    /// and its neighbours'.
    func powerAura(for unit: BreachUnit, in region: Int, state: BreachState) -> Int {
        guard let here = state.board?.regions[safe: region] else { return 0 }
        var bonus = 0
        for source in here.programs {
            guard let ability = ability(of: source), ability.op == .power, ability.trigger == .ongoing else {
                continue
            }
            // Counting regions held while power is counted would loop:
            // validation refuses it, and this makes sure.
            guard ability.scale != .regionHeld else { continue }
            if reaches(ability.target, mine: source.uid == unit.uid) {
                bonus += (ability.amount ?? 0) * powerCount(ability, uid: source.uid, region: region, in: state)
            }
        }
        return bonus
    }

    /// A one-shot `power` ability acts: the card `source` in `region`
    /// changes the power of its target for good.
    func firePower(
        _ ability: BreachAbility, source: Int, region: Int, _ state: inout BreachState, _ events: inout [BreachEvent]
    ) {
        let amount = (ability.amount ?? 0) * powerCount(ability, uid: source, region: region, in: state)
        guard amount != 0, var board = state.board, board.regions.indices.contains(region) else { return }
        let name = board.regions[region].name
        if ability.target == .sysop {
            guard !board.regions[region].ice.isEmpty else { return }
            for slot in board.regions[region].ice.indices {
                board.regions[region].ice[slot].power = max(0, board.regions[region].ice[slot].power + amount)
            }
            state.board = board
            events.append(.sysopWeakened(region: name, amount: -amount))
            return
        }
        for slot in board.regions[region].programs.indices {
            let unit = board.regions[region].programs[slot]
            guard reaches(ability.target, mine: unit.uid == source) else { continue }
            board.regions[region].programs[slot].power = max(0, unit.power + amount)
            let after = board.regions[region].programs[slot].power
            // A hidden card's power is its secret: no event shows it.
            if !unit.hidden {
                events.append(
                    .grew(uid: unit.uid, name: content.card(unit.cardID)?.name ?? "", region: name, power: after))
            }
        }
        state.board = board
    }

    /// Every card in `region` whose `power` ability waits for `trigger`
    /// acts, except `except` (the card that set it off).
    func firePowers(
        _ trigger: BreachAbility.Trigger, in region: Int, except: Int? = nil, _ state: inout BreachState,
        _ events: inout [BreachEvent]
    ) {
        let units = state.board?.regions[safe: region]?.programs ?? []
        for unit in units where unit.uid != except {
            guard let ability = ability(of: unit), ability.op == .power, ability.trigger == trigger else { continue }
            // It may have been deleted by an earlier one.
            guard state.board?.regions[region].programs.contains(where: { $0.uid == unit.uid }) == true else {
                continue
            }
            firePower(ability, source: unit.uid, region: region, &state, &events)
        }
    }

    /// Whether a `power` ability with `target` reaches one of your cards:
    /// `mine` when that card is the ability's own.
    private func reaches(_ target: BreachAbility.Target?, mine: Bool) -> Bool {
        switch target ?? .itself {
        case .itself: mine
        case .others: !mine
        case .yours: true
        case .sysop: false
        }
    }

    /// The preview's note for a one-shot ON PLAY `power`: `OTHERS +2`.
    func powerNote(_ ability: BreachAbility, uid: Int, region: Int, in state: BreachState) -> String? {
        guard ability.op == .power, ability.trigger == .onPlay else { return nil }
        let amount = (ability.amount ?? 0) * powerCount(ability, uid: uid, region: region, in: state)
        let signed = amount < 0 ? "\(amount)" : "+\(amount)"
        switch ability.target ?? .itself {
        case .itself: return signed
        case .others: return "OTHERS \(signed)"
        case .yours: return "ALL YOURS \(signed)"
        case .sysop: return "SYSOP \(signed)"
        }
    }
}
