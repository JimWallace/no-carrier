/// The region breach (addendum 05): the player and the sysop play cards
/// into the server's three regions; the side with more power holds each
/// one. The sysop shows its next moves before the player commits. When the
/// window closes, holding enough regions gives ROOT.
extension BreachEngine {
    // MARK: - Start

    func startContest(
        seed: UInt64, roleID: String, deck: [String]?, owned: Int?, rig: (BreachServer) -> BreachServerRig?
    ) -> (BreachState, [BreachEvent]) {
        guard let contest = content.regions else {
            return start(seed: seed, roleID: roleID, deck: deck, owned: owned, regions: false, rig: rig)
        }
        var rng = Xoshiro256StarStar(seed: Seed.derive(seed, "breach"))
        var server = generate(roleID: roleID, owned: owned, rng: &rng)
        server.rig = rig(server)
        let known = server.tags.filter { !(content.tag($0)?.isHidden ?? false) }
        var cards = (deck ?? contest.starterDeck).enumerated().map { CardInstance(uid: $0.offset, cardID: $0.element) }
        rng.shuffle(&cards)
        let sysopRig = contest.sysopRig(roleID)
        var sysopDeck = (sysopRig?.deck ?? []).enumerated().map {
            CardInstance(uid: Self.sysopUIDs + $0.offset, cardID: $0.element)
        }
        rng.shuffle(&sysopDeck)
        // Without an alarm, the rules about noise mean nothing: leave them out.
        let noisy = contest.sysopRig(roleID)?.alarm ?? true
        var rules = contest.rules.filter { noisy || ($0.op != .loud && $0.op != .quiet) }.map(\.id)
        rng.shuffle(&rules)
        let regions = contest.regions.enumerated().map { index, name in
            BreachRegionState(
                name: name, ruleID: index < rules.count ? rules[index] : nil, revealed: false, programs: [], ice: [],
                trapped: false)
        }
        var pool = sysopRig?.traitPool ?? []
        rng.shuffle(&pool)
        var state = BreachState(seed: seed, server: server, known: known, drawPile: cards, password: 0, rng: rng)
        var board = BreachBoard(regions: regions, sysopDeck: sysopDeck, sysopHand: [], sysopEnergy: 0, sysopNext: [])
        board.traits = Array(pool.prefix(sysopRig?.traits ?? 0))
        board.scouted = regions.map { _ in false }
        state.board = board
        let roleName = content.role(roleID)?.name ?? roleID.uppercased()
        var events: [BreachEvent] = [.started(server: server.name, role: roleName)]
        sysopDraw(sysopRig?.openingHand ?? 0, &state)
        startContestTurn(&state, &events)
        return (state, events)
    }

    /// Sysop card uids start here, apart from the player's.
    static let sysopUIDs = 1000

    // MARK: - What the player can see

    /// A region's power for one side, with its rule and every ONGOING and
    /// FINISHER ability counted. `seenBySysop` leaves out HIDDEN programs.
    public func power(of index: Int, player: Bool, in state: BreachState, seenBySysop: Bool = false) -> Int {
        guard let region = state.board?.regions[safe: index] else { return 0 }
        let rule = activeRule(of: index, in: state)
        if !player {
            let bonus = rule?.op == .iceBonus ? (rule?.amount ?? 0) : 0
            return region.ice.reduce(0) { $0 + $1.power + bonus }
        }
        let units = region.programs.filter { !(seenBySysop && $0.hidden) }
        return units.reduce(0) { $0 + unitPower($1, in: index, state: state) }
    }

    /// One program's power where it stands.
    public func unitPower(_ unit: BreachUnit, in index: Int, state: BreachState) -> Int {
        guard let region = state.board?.regions[safe: index] else { return unit.power }
        var power = unit.power
        if let rule = activeRule(of: index, in: state), rule.op == .bonus { power += rule.amount ?? 0 }
        for other in region.programs where other.uid != unit.uid {
            if let ability = ability(of: other), ability.op == .boost { power += ability.amount ?? 0 }
        }
        if let ability = ability(of: unit), ability.op == .home, ability.region == region.name {
            power += ability.amount ?? 0
        }
        power += powerAura(for: unit, in: index, state: state)
        if let ability = ability(of: unit), ability.op == .perCard {
            let others = region.programs.count - 1 + region.ice.count
            power += (ability.amount ?? 0) * others
        }
        return power
    }

    /// Whether noise counts in this breach: always in the chain; in a
    /// region breach, when the sysop's rig says so.
    public func alarmCounts(_ state: BreachState) -> Bool {
        guard state.board != nil else { return true }
        return content.regions?.sysopRig(state.server.roleID)?.alarm ?? true
    }

    /// The region's rule, once revealed.
    public func activeRule(of index: Int, in state: BreachState) -> BreachRegionRule? {
        guard let region = state.board?.regions[safe: index], region.revealed, let id = region.ruleID else {
            return nil
        }
        return content.regions?.rule(id)
    }

    public func holds(_ index: Int, in state: BreachState) -> Bool {
        power(of: index, player: true, in: state) > power(of: index, player: false, in: state)
    }

    /// The regions the player holds now, by name.
    public func heldRegions(_ state: BreachState) -> [String] {
        guard let board = state.board else { return [] }
        return board.regions.indices.filter { holds($0, in: state) }.map { board.regions[$0].name }
    }

    /// What a card does in the region breach, as its face reads.
    public func regionRules(_ card: BreachCard) -> String {
        guard let power = card.power else { return rules(card) }
        // The power is the card's badge, not its text.
        _ = power
        guard let ability = card.ability else { return "" }
        return "\(ability.keyword): \(ability.text)"
    }

    /// What playing hand card `handIndex` into `region` would do, as the
    /// region shows it while the card is picked up: `PWR 5 (OPEN PORT +2)`,
    /// or why it cannot go there.
    public func preview(_ handIndex: Int, into region: Int, in state: BreachState) -> String {
        if let reason = contestRejection(of: .playInto(handIndex: handIndex, region: region), in: state) {
            // A full region under 2400 BAUD says so by its rule.
            if reason == .regionFull, let rule = activeRule(of: region, in: state), rule.op == .cap {
                return "ONLY \(rule.amount ?? 0) FIT HERE"
            }
            return reason.label
        }
        guard let instance = state.hand[safe: handIndex], let card = content.card(instance.cardID),
            let base = card.power, var after = state.board
        else { return "" }
        if after.regions[region].trapped { return "HONEYPOT: IT WILL BE DELETED" }
        let unit = BreachUnit(
            uid: instance.uid, cardID: card.id, power: base, hidden: card.ability?.op == .hidden, stolen: false)
        after.regions[region].programs.append(unit)
        var trial = state
        trial.board = after
        var notes: [String] = []
        if let rule = activeRule(of: region, in: state) {
            switch rule.op {
            case .bonus: notes.append("\(rule.name) +\(rule.amount ?? 0)")
            case .double where card.ability?.keyword == "ON PLAY": notes.append("\(rule.name): TWICE")
            case .loud where card.loud > 0: notes.append("\(rule.name): LOUD X\((rule.amount ?? 100) / 100)")
            default: break
            }
        }
        notes += abilityNotes(card, into: region, in: state) + traitNotes(card, into: region, in: state)
        // An ON PLAY power counts with the card already placed, as in play.
        if let ability = card.ability, let note = powerNote(ability, uid: unit.uid, region: region, in: trial) {
            notes.append(note)
        }
        let text = "\(unitPower(unit, in: region, state: trial))"
        return notes.isEmpty ? text : text + " (" + notes.joined(separator: ", ") + ")"
    }

    /// What an ON PLAY ability would hit here: `DELETES FIREWALL 3`.
    private func abilityNotes(_ card: BreachCard, into region: Int, in state: BreachState) -> [String] {
        guard let ability = card.ability, let board = state.board else { return [] }
        let ice = board.regions[region].ice
        switch ability.op {
        case .kill:
            guard let weakest = ice.min(by: { $0.power < $1.power }) else { return ["NOTHING TO DELETE"] }
            return ["DELETES \(sysopName(weakest)) \(weakest.power)"]
        case .steal:
            let able = ice.filter { $0.power <= ability.amount ?? 0 }
            guard let weakest = able.min(by: { $0.power < $1.power }) else { return ["NOTHING TO STEAL"] }
            guard board.regions[region].programs.count + 1 < capacity(of: region, in: state) else {
                return ["NO ROOM TO STEAL"]
            }
            return ["STEALS \(sysopName(weakest)) \(weakest.power)"]
        default:
            return []
        }
    }

    /// What the sysop's known traits would do to this play.
    private func traitNotes(_ card: BreachCard, into region: Int, in state: BreachState) -> [String] {
        guard let board = state.board else { return [] }
        var notes: [String] = []
        if card.loud > 0, let ids = activeTrait(.ids, in: state), board.knownTraits.contains(ids.id),
            board.regions[region].ice.count < content.regions?.slots ?? 0
        {
            notes.append("\(ids.name): SYSOP +\(ids.amount ?? 0) HERE")
        }
        if let patch = activeTrait(.autoPatch, in: state), board.knownTraits.contains(patch.id),
            patch.region == board.regions[region].name, let every = patch.amount, every > 0,
            state.turn.isMultiple(of: every)
        {
            notes.append("\(patch.name) THIS TURN")
        }
        return notes
    }

    /// Why a hand card cannot be played into any region now, or nil: the
    /// region breach's refusal for the card's face.
    public func contestRefusal(_ card: BreachCard, in state: BreachState) -> BreachRejectReason? {
        guard card.power != nil else { return .wrongSystem }
        return state.energy >= card.cost ? nil : .noEnergy
    }

    /// How many of the player's cards fit in a region: its slots, or fewer
    /// under 2400 BAUD.
    func capacity(of region: Int, in state: BreachState) -> Int {
        let slots = content.regions?.slots ?? 0
        guard let rule = activeRule(of: region, in: state), rule.op == .cap else { return slots }
        return min(slots, rule.amount ?? 0)
    }

    func ability(of unit: BreachUnit) -> BreachAbility? {
        unit.stolen ? nil : content.card(unit.cardID)?.ability
    }

    // MARK: - Actions

    func contestRejection(of action: BreachAction, in state: BreachState) -> BreachRejectReason? {
        switch action {
        case .endTurn, .jackOut:
            return nil
        case .play:
            return .needsRegion
        case .playInto(let index, let region):
            guard let instance = state.hand[safe: index], let card = content.card(instance.cardID) else {
                return .noSuchCard
            }
            guard card.power != nil else { return .wrongSystem }
            guard let board = state.board, board.regions.indices.contains(region) else { return .needsRegion }
            if board.regions[region].programs.count >= capacity(of: region, in: state) { return .regionFull }
            if let rule = activeRule(of: region, in: state), rule.op == .quiet && card.loud > 0 { return .tooLoud }
            return state.energy >= card.cost ? nil : .noEnergy
        }
    }

    func applyContest(_ action: BreachAction, to state: BreachState) -> (BreachState, [BreachEvent]) {
        if let reason = rejection(of: action, in: state) { return (state, [.rejected(reason)]) }
        var next = state
        var events: [BreachEvent] = []
        switch action {
        case .playInto(let index, let region):
            playContest(index, into: region, &next, &events)
        case .endTurn:
            endContestTurn(&next, &events)
        case .jackOut:
            let held = next.board?.heldAtStart ?? 0
            next.outcome = .jackedOut(depth: held)
            events.append(.ended(.jackedOut(depth: held), prize: prize(of: next)?.name))
            finish(&next, &events)
        case .play:
            break
        }
        return (next, events)
    }

    private func playContest(_ index: Int, into region: Int, _ state: inout BreachState, _ events: inout [BreachEvent])
    {
        let instance = state.hand.remove(at: index)
        guard let card = content.card(instance.cardID), var board = state.board else { return }
        state.energy -= card.cost
        let rule = activeRule(of: region, in: state)
        let percent = rule?.op == .loud ? (rule?.amount ?? 100) : 100
        if alarmCounts(state) { state.alarm += card.loud * content.loudAlarm * percent / 100 }
        state.discardPile.append(instance)
        let name = board.regions[region].name
        if board.regions[region].trapped {
            board.regions[region].trapped = false
            state.board = board
            events.append(.trapSprung(card: card.name, region: name))
            checkAlarm(&state, &events)
            return
        }
        let unit = BreachUnit(
            uid: instance.uid, cardID: card.id, power: card.power ?? 0, hidden: card.ability?.op == .hidden,
            stolen: false)
        board.regions[region].programs.append(unit)
        state.board = board
        events.append(
            .programRun(uid: unit.uid, card: card.name, region: name, power: unitPower(unit, in: region, state: state)))
        let times = rule?.op == .double ? 2 : 1
        for _ in 0..<times { onPlay(card, uid: unit.uid, region: region, &state, &events) }
        firePowers(.onYourPlay, in: region, except: unit.uid, &state, &events)
        if card.loud > 0, let ids = activeTrait(.ids, in: state) {
            addTraitICE(ids, region: region, &state, &events)
        }
        checkAlarm(&state, &events)
    }

    private func onPlay(
        _ card: BreachCard, uid: Int, region: Int, _ state: inout BreachState, _ events: inout [BreachEvent]
    ) {
        guard let ability = card.ability, var board = state.board else { return }
        let name = board.regions[region].name
        let ice = board.regions[region].ice
        switch ability.op {
        case .kill:
            guard let weakest = ice.indices.min(by: { ice[$0].power < ice[$1].power }) else { return }
            let gone = board.regions[region].ice.remove(at: weakest)
            events.append(.iceDeleted(uid: gone.uid, name: sysopName(gone), region: name))
        case .steal:
            let limit = ability.amount ?? 0
            let able = ice.indices.filter { ice[$0].power <= limit }
            guard let weakest = able.min(by: { ice[$0].power < ice[$1].power }) else { return }
            guard board.regions[region].programs.count < capacity(of: region, in: state) else { return }
            let taken = board.regions[region].ice.remove(at: weakest)
            board.regions[region].programs.append(
                BreachUnit(uid: taken.uid, cardID: taken.cardID, power: taken.power, hidden: false, stolen: true))
            events.append(.iceStolen(uid: taken.uid, name: sysopName(taken), region: name))
        case .fingerprint:
            let hidden = board.traits.contains { !board.knownTraits.contains($0) }
            if hidden {
                reveal(traits: 1, how: "FINGERPRINT", &state, &events)
            } else {
                draw(1, &state, &events)
            }
            return
        case .sniff:
            learn(BreachIntel.Spec.allCases, &state, &events)
            return
        case .draw:
            draw(ability.amount ?? 0, &state, &events)
            return
        case .power:
            if ability.trigger == .onPlay { firePower(ability, source: uid, region: region, &state, &events) }
            return
        // These change the state outside the board: the local copy is not
        // written back.
        case .energy:
            state.board?.energyNext += ability.amount ?? 0
            events.append(.energyBanked(amount: ability.amount ?? 0))
            return
        case .scrub:
            guard alarmCounts(state) else { return }
            let before = state.alarm
            state.alarm = max(0, state.alarm - (ability.amount ?? 0))
            events.append(.alarmScrubbed(amount: before - state.alarm))
            return
        default:
            return
        }
        state.board = board
    }

    /// A card on the board by name, whichever side it came from.
    public func sysopName(_ unit: BreachUnit) -> String {
        content.regions?.sysopCard(unit.cardID)?.name ?? content.regions?.trait(unit.cardID)?.name
            ?? content.card(unit.cardID)?.name ?? unit.cardID.uppercased()
    }

    // MARK: - Turns

    private func endContestTurn(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard var board = state.board else { return }
        for region in board.regions.indices {
            for slot in board.regions[region].programs.indices {
                let unit = board.regions[region].programs[slot]
                guard let ability = ability(of: unit), ability.op == .grow else { continue }
                board.regions[region].programs[slot].power += ability.amount ?? 0
                let grown = board.regions[region].programs[slot]
                events.append(
                    .grew(
                        uid: unit.uid, name: content.card(unit.cardID)?.name ?? "", region: board.regions[region].name,
                        power: grown.power))
            }
        }
        state.board = board
        for region in board.regions.indices { firePowers(.eachTurn, in: region, &state, &events) }
        backupTapes(&state, &events)
        for play in board.sysopNext {
            sysopPlay(play, &state, &events)
            checkAlarm(&state, &events)
            if state.isOver { return }
        }
        state.board?.sysopNext = []
        autoPatch(&state, &events)
        scout(&state, &events)
        if state.turn >= (content.regions?.window ?? 0) {
            closeWindow(&state, &events)
        } else {
            startContestTurn(&state, &events)
        }
    }

    private func sysopPlay(_ play: BreachSysopPlay, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard var board = state.board, let card = content.regions?.sysopCard(play.card.cardID) else { return }
        board.sysopHand.removeAll { $0.uid == play.card.uid }
        let regionName = play.region.map { board.regions[$0].name }
        // A card that adds to the sysop's side tells its own story (iceUp).
        if card.op != .ice { events.append(.sysopPlays(card: card.name, region: regionName)) }
        let amount = card.amount ?? 0
        if let region = play.region, let name = regionName {
            switch card.op {
            case .ice:
                guard board.regions[region].ice.count < content.regions?.slots ?? 0 else { break }
                board.regions[region].ice.append(
                    BreachUnit(uid: play.card.uid, cardID: card.id, power: amount, hidden: false, stolen: false))
                state.board = board
                events.append(
                    .iceUp(
                        uid: play.card.uid, card: card.name, region: name,
                        power: amount))
                firePowers(.onSysopPlay, in: region, &state, &events)
                return
            case .kill:
                let programs = board.regions[region].programs
                let shielded = programs.contains { ability(of: $0)?.op == .protect }
                let targets = programs.indices.filter { !programs[$0].hidden }
                if !shielded, let strongest = targets.max(by: { programs[$0].power < programs[$1].power }) {
                    let gone = board.regions[region].programs.remove(at: strongest)
                    events.append(.programDeleted(uid: gone.uid, name: sysopOrCardName(gone), region: name))
                }
            case .weaken:
                for slot in board.regions[region].programs.indices {
                    board.regions[region].programs[slot].power = max(
                        0, board.regions[region].programs[slot].power - amount)
                }
                events.append(.weakened(region: name, amount: amount))
            case .trap:
                board.regions[region].trapped = true
                events.append(.trapSet(region: name))
            case .alarm:
                break
            }
        }
        state.board = board
        if card.op == .alarm && alarmCounts(state) { state.alarm += amount }
    }

    private func sysopOrCardName(_ unit: BreachUnit) -> String {
        unit.stolen ? sysopName(unit) : (content.card(unit.cardID)?.name ?? unit.cardID.uppercased())
    }

    private func startContestTurn(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard let contest = content.regions else { return }
        state.turn += 1
        state.energy = min(contest.startEnergy + state.turn - 1, contest.maxEnergy) + (state.board?.energyNext ?? 0)
        state.board?.energyNext = 0
        events.append(.turnStarted(turn: state.turn, energy: state.energy))
        let reveal = state.turn - 1
        if var board = state.board, board.regions.indices.contains(reveal), !board.regions[reveal].revealed {
            board.regions[reveal].revealed = true
            state.board = board
            if let rule = activeRule(of: reveal, in: state) {
                events.append(.ruleRevealed(region: board.regions[reveal].name, rule: rule.name, text: rule.text))
            }
        }
        draw((state.turn == 1 ? contest.openingHand : 0) + contest.drawPerTurn, &state, &events)
        let rig = contest.sysopRig(state.server.roleID)
        if state.turn > 1 { sysopDraw(rig?.drawPerTurn ?? 0, &state) }
        state.board?.sysopEnergy = min((rig?.startEnergy ?? 0) + state.turn - 1, rig?.maxEnergy ?? 0)
        if let admin = activeTrait(.secondAdmin, in: state), admin.turn == state.turn {
            state.board?.sysopEnergy += admin.amount ?? 0
            fire(admin, &state, &events)
        }
        let held = heldRegions(state).count
        state.board?.heldAtStart = held
        var order = Array(content.regions?.regions.indices ?? 0..<0)
        state.rng.shuffle(&order)
        state.board?.regionOrder = order
        var plan = sysopPlan(state)
        if state.turn == 1, let lazy = activeTrait(.lazyAdmin, in: state) {
            plan = []
            fire(lazy, &state, &events)
        }
        state.board?.sysopNext = plan
        events.append(.sysopWillPlay(plan.map { describe($0, in: state) }))
    }

    /// The player draws up to `count` cards, to the hand limit.
    private func draw(_ count: Int, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        let limit = content.regions?.maxHand ?? 0
        var drawn: [String] = []
        for _ in 0..<count where state.hand.count < limit && !state.drawPile.isEmpty {
            let card = state.drawPile.removeFirst()
            state.hand.append(card)
            drawn.append(name(card))
        }
        if !drawn.isEmpty { events.append(.drew(cards: drawn)) }
    }

    private func sysopDraw(_ count: Int, _ state: inout BreachState) {
        guard var board = state.board else { return }
        for _ in 0..<count where !board.sysopDeck.isEmpty {
            board.sysopHand.append(board.sysopDeck.removeFirst())
        }
        state.board = board
    }

    /// A planned sysop move as its telegraph reads: `FIREWALL INTO NETWORK`.
    public func describe(_ play: BreachSysopPlay, in state: BreachState) -> String {
        let name = content.regions?.sysopCard(play.card.cardID)?.name ?? play.card.cardID.uppercased()
        guard let region = play.region, let target = state.board?.regions[safe: region] else { return name }
        return "\(name) INTO \(target.name)"
    }

    private func closeWindow(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        let held = heldRegions(state)
        let needed = content.regions?.hold ?? 0
        events.append(.windowClosed(held: held, needed: needed))
        let outcome: BreachOutcome = held.count >= needed ? .rooted : .timeUp(held: held.count)
        state.outcome = outcome
        events.append(.ended(outcome, prize: prize(of: state)?.name))
        finish(&state, &events)
    }
}
