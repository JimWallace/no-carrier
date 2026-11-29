/// The region breach (addendum 05): three regions, each a lock that
/// programs break and the sysop resets; hold enough of them when the
/// connection window closes and the machine is yours. The chain's rules
/// run unchanged around it; these are the places where it differs.
extension BreachEngine {
    /// Whether `state` is a region breach.
    public func isRegionBreach(_ state: BreachState) -> Bool {
        state.regionLeft != nil && content.regions != nil
    }

    /// The regions, in screen order.
    public var regionList: [BreachRegionDefinition] { content.regions?.list ?? [] }

    /// Whether the player holds region `index` now.
    public func holds(_ index: Int, in state: BreachState) -> Bool {
        regionList.indices.contains(index) && state.access.contains(regionList[index].access)
    }

    /// The regions held now, by name.
    public func heldRegions(_ state: BreachState) -> [String] {
        regionList.indices.filter { holds($0, in: state) }.map { regionList[$0].name }
    }

    /// The turn at whose end the window closes.
    public var window: Int { content.regions?.window ?? 0 }

    /// The region the sysop's move would take back, if any.
    public func region(hitBy intent: BreachIntent) -> Int? {
        let removes = intent.removes ?? []
        if let index = regionList.firstIndex(where: { removes.contains($0.access) }) { return index }
        // A patch makes a lock harder the next time it resets.
        guard let patched = intent.to else { return nil }
        return regionList.firstIndex { $0.harderTag == patched }
    }

    /// What a region's lock starts at on this server.
    func strength(of region: BreachRegionDefinition, in state: BreachState) -> Int {
        if region.isPassword { return state.passwordMax }
        if let tag = region.harderTag, let harder = region.harderStrength, state.server.has(tag) { return harder }
        return region.strength
    }

    func startRegions(_ state: inout BreachState) {
        let strengths = regionList.map { strength(of: $0, in: state) }
        state.regionLeft = strengths
        state.regionMax = strengths
    }

    /// Whether `access` stands for a region, so only breaking the lock
    /// gives it (ROOT too: only the window gives the machine).
    func regionGuards(_ access: String, in state: BreachState) -> Bool {
        guard isRegionBreach(state) else { return false }
        return access == "root" || regionList.contains { $0.access == access }
    }

    func passwordRegion(_ state: BreachState) -> BreachRegionDefinition? {
        guard isRegionBreach(state) else { return nil }
        return regionList.first(where: \.isPassword)
    }

    /// Keeps ACCOUNTS' lock the same as the password meter.
    func syncPasswordRegion(_ state: inout BreachState) {
        guard isRegionBreach(state), let index = regionList.firstIndex(where: \.isPassword) else { return }
        state.regionLeft?[index] = state.password
        state.regionMax?[index] = state.passwordMax
    }

    /// Whether running `card` could change anything in a region breach.
    func regionGains(_ card: BreachCard, in state: BreachState) -> Bool {
        if card.isReveal { return state.server.tags.contains { !state.known.contains($0) } }
        if card.isPivot { return !state.halfLoud }
        if card.isPrimer { return !state.primed }
        if card.chips && !state.access.contains("login") { return true }
        return card.regionHits.contains { hit in
            guard let index = index(of: hit.region) else { return false }
            return !holds(index, in: state)
        }
    }

    func index(of regionID: String) -> Int? {
        regionList.firstIndex { $0.id == regionID }
    }

    /// The card's hits on the regions' locks; a lock at 0 gives its access.
    func hitRegions(_ card: BreachCard, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        for hit in card.regionHits {
            guard let index = index(of: hit.region), !holds(index, in: state) else { continue }
            let region = regionList[index]
            if region.isPassword {
                chip(hit.amount, by: card.name, &state, &events)
                continue
            }
            let before = depth(state)
            let left = max(0, (state.regionLeft?[index] ?? 0) - hit.amount)
            state.regionLeft?[index] = left
            events.append(.regionHit(region: region.name, by: card.name, amount: hit.amount, left: left))
            if left == 0 {
                state.access.append(region.access)
                events.append(.regionTaken(region: region.name))
                reached(from: before, &state, &events)
            }
        }
    }

    /// The sysop took `removed` back: those regions' locks are whole again,
    /// at this server's strength now (a patched kernel is harder).
    func resetRegions(_ removed: [String], _ state: inout BreachState) -> [String] {
        guard isRegionBreach(state) else { return [] }
        var lost: [String] = []
        for (index, region) in regionList.enumerated() where removed.contains(region.access) {
            let full = strength(of: region, in: state)
            state.regionLeft?[index] = full
            state.regionMax?[index] = full
            lost.append(region.name)
        }
        syncPasswordRegion(&state)
        return lost
    }

    /// In a region breach the sysop does not waste a move on a region the
    /// player does not hold.
    func sysopMoveMatters(_ intent: BreachIntent, in state: BreachState) -> Bool {
        guard isRegionBreach(state) else { return true }
        let removes = intent.removes ?? []
        if !removes.isEmpty { return removes.contains(where: state.access.contains) }
        if let tag = intent.patches { return state.server.has(tag) }
        return true
    }

    func windowCloses(_ state: BreachState) -> Bool {
        isRegionBreach(state) && !state.isOver && state.turn >= window
    }

    /// The window closes: enough regions held and the machine is yours;
    /// fewer, and the line drops with only what was banked.
    func closeWindow(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        let held = heldRegions(state)
        let needed = content.regions?.hold ?? 0
        events.append(.windowClosed(held: held, needed: needed))
        if held.count >= needed {
            state.access.append("root")
            state.outcome = .rooted
            events.append(.ended(.rooted, prize: prize(of: state)?.name))
        } else {
            state.outcome = .traced
            events.append(.ended(.traced, prize: prize(of: state)?.name))
        }
        finish(&state, &events)
    }

    /// A program's rules in the region breach: what it does to which lock,
    /// in ten words or fewer. Built from its data.
    public func regionRules(_ card: BreachCard) -> String {
        if card.isReveal || card.isPivot { return rules(card) }
        var does: [String] = []
        let needs =
            card.neededTags.map { content.label(tag: $0) }
            + (card.oneOfTags.isEmpty ? [] : [card.oneOfTags.map { content.label(tag: $0) }.joined(separator: " OR ")])
            + (card.neededOwned > 0 ? ["AN OWNED NEIGHBOUR"] : []) + ((card.needsPrimed ?? false) ? ["A SETUP"] : [])
        if let chip = card.chip, chip > 0, let accounts = regionList.first(where: \.isPassword) {
            does.append("\(accounts.name) -\(chip).")
        }
        if let chip = card.chipPerOwned, chip > 0 { does.append("PASSWORD -\(chip) PER NEIGHBOUR.") }
        if card.isPrimer { does.append("SETS UP A PAYLOAD.") }
        if let daemon = card.daemon {
            if let chip = daemon.chipPerTurn { does.append("RUNS: PASSWORD -\(chip) A TURN.") }
            if let turns = daemon.afterTurns {
                let hits = card.regionHits.compactMap { hit in index(of: hit.region).map { regionList[$0].name } }
                does.append("RUNS: BREAKS \(hits.joined(separator: ", ")) IN \(turns) TURNS.")
            }
        } else {
            for hit in card.regionHits {
                guard let index = index(of: hit.region) else { continue }
                does.append("\(regionList[index].name) -\(hit.amount).")
            }
        }
        let needText = needs.isEmpty ? "" : "NEEDS " + needs.joined(separator: ", ") + ". "
        return needText + does.joined(separator: " ")
    }

    /// A region turn: energy ramps with the turn; the opening hand on turn
    /// 1, then one card a turn from the deck, which never reshuffles.
    func startRegionTurn(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard let regions = content.regions else { return }
        state.energy = min(regions.startEnergy + state.turn - 1, regions.maxEnergy)
        events.append(.turnStarted(turn: state.turn, energy: state.energy))
        let count = (state.turn == 1 ? regions.openingHand : 0) + regions.drawPerTurn
        var drawn: [String] = []
        for _ in 0..<count where state.hand.count < regions.maxHand && !state.drawPile.isEmpty {
            let card = state.drawPile.removeFirst()
            state.hand.append(card)
            drawn.append(name(card))
        }
        if !drawn.isEmpty { events.append(.drew(cards: drawn)) }
    }
}
