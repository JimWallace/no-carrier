/// The breach's pure reducer (addendum 04): a state and an action in, a new
/// state and the events out. All randomness comes from the PRNG in the
/// state, so a seed and an action list replay exactly.
///
/// Each stage is its own kind of lock: services for the foothold, a
/// password meter to chip (or skip) for credentials, a combo for the shell,
/// the machine's properties or its neighbours' trust for root.
public struct BreachEngine: Sendable {
    public let content: BreachContent

    public init(content: BreachContent) {
        self.content = content
    }

    /// What a property is to the player: true, false, or not yet known.
    public enum TagStatus: Sendable, Equatable {
        case yes
        case no
        case unknown
    }

    // MARK: - Start

    /// Generates a server of role `roleID` and starts turn 1 with `deck`
    /// (the starter deck when nil). `owned` sets the owned neighbours
    /// instead of the role's roll. `rig` draws the server's hardware
    /// (`BreachRigGenerator`); it draws from its own seed, so no draw here
    /// moves.
    public func start(
        seed: UInt64, roleID: String, deck: [String]? = nil, owned: Int? = nil, regions: Bool = false,
        rig: (BreachServer) -> BreachServerRig? = { _ in nil }
    ) -> (BreachState, [BreachEvent]) {
        var rng = Xoshiro256StarStar(seed: Seed.derive(seed, "breach"))
        var server = generate(roleID: roleID, owned: owned, rng: &rng)
        server.rig = rig(server)
        let known = server.tags.filter { !(content.tag($0)?.isHidden ?? false) }
        var cards = (deck ?? content.starterDeck).enumerated().map { CardInstance(uid: $0.offset, cardID: $0.element) }
        rng.shuffle(&cards)
        let password = server.has("policy:weak") ? content.password.weak : content.password.strong
        var state = BreachState(
            seed: seed, server: server, known: known, drawPile: cards, password: password, rng: rng)
        if regions { startRegions(&state) }
        let roleName = content.role(roleID)?.name ?? roleID.uppercased()
        var events: [BreachEvent] = [.started(server: server.name, role: roleName)]
        plan(&state, &events)
        startTurn(&state, &events)
        return (state, events)
    }

    /// The server's OS from the role, some of its services, a roll for its
    /// password policy and kernel, and its owned neighbours.
    private func generate(roleID: String, owned: Int?, rng: inout Xoshiro256StarStar) -> BreachServer {
        guard let role = content.role(roleID), let osID = rng.pick(role.osFamilies), let os = content.os(osID) else {
            return BreachServer(roleID: roleID, name: "UNKNOWN", osID: "", tags: [])
        }
        let count = min(
            rng.nextInt(in: role.services.min...max(role.services.min, role.services.max)), os.services.count)
        var shuffled = os.services
        rng.shuffle(&shuffled)
        let chosen = Array(shuffled.prefix(count))
        let services = os.services.filter { chosen.contains($0) }
        let policy = rng.nextInt(below: 100) < role.weakPolicyPercent ? "policy:weak" : "policy:strong"
        let kernel = rng.nextInt(below: 100) < role.oldKernelPercent ? "kernel:old" : "kernel:patched"
        let neighbours = role.ownedNeighbours
        let rolled = rng.nextInt(in: neighbours.min...max(neighbours.min, neighbours.max))
        return BreachServer(
            roleID: roleID, name: os.name, osID: os.id, tags: os.tags + services + [policy, kernel],
            ownedNeighbours: max(0, owned ?? rolled))
    }

    // MARK: - Actions

    public func apply(_ action: BreachAction, to state: BreachState) -> (BreachState, [BreachEvent]) {
        if let reason = rejection(of: action, in: state) {
            return (state, [.rejected(reason)])
        }
        var next = state
        var events: [BreachEvent] = []
        switch action {
        case .play(let index):
            play(index, &next, &events)
        case .endTurn:
            endTurn(&next, &events)
        case .jackOut:
            let depth = depth(next)
            next.outcome = .jackedOut(depth: depth)
            events.append(.ended(.jackedOut(depth: depth), prize: prize(of: next)?.name))
            finish(&next, &events)
        }
        return (next, events)
    }

    /// The programs offered after a breach of `seed` that was not traced:
    /// `run.offered` different ones from the pool. They draw from
    /// their own seed, so the breach's draws do not move.
    public func rewardOffer(seed: UInt64, regions: Bool = false) -> [String] {
        var rng = Xoshiro256StarStar(seed: Seed.derive(seed, "reward"))
        var pool = regions ? (content.regions?.pool ?? content.run.pool) : content.run.pool
        rng.shuffle(&pool)
        return Array(pool.prefix(content.run.offered))
    }

    /// Why `action` cannot run in `state`, or nil when it can.
    public func rejection(of action: BreachAction, in state: BreachState) -> BreachRejectReason? {
        guard !state.isOver else { return .over }
        switch action {
        case .play(let index):
            guard state.hand.indices.contains(index), let card = content.card(state.hand[index].cardID) else {
                return .noSuchCard
            }
            return refusal(card, in: state)
        case .endTurn, .jackOut:
            return nil
        }
    }

    /// Why `card` cannot run now, or nil when it can. A property not yet
    /// known does not stop it: the program finds out when it runs. The most
    /// lasting reason comes first: a wrong system never changes.
    public func refusal(_ card: BreachCard, in state: BreachState) -> BreachRejectReason? {
        if card.neededTags.contains(where: { status($0, in: state) == .no }) { return .wrongSystem }
        if !card.oneOfTags.isEmpty && card.oneOfTags.allSatisfy({ status($0, in: state) == .no }) {
            return .wrongSystem
        }
        guard state.server.ownedNeighbours >= card.neededOwned else { return .needsOwned }
        // The region breach has no chain: any region can be hit first.
        guard isRegionBreach(state) || card.needed.allSatisfy(state.access.contains) else { return .missingAccess }
        if (card.needsPrimed ?? false) && !state.primed { return .needsSetup }
        if card.daemon != nil && state.daemons.count >= content.ram { return .ramFull }
        guard state.energy >= card.cost else { return .noEnergy }
        return gains(card, in: state) ? nil : .nothingToGain
    }

    /// Whether running `card` now could change anything.
    private func gains(_ card: BreachCard, in state: BreachState) -> Bool {
        if isRegionBreach(state) { return regionGains(card, in: state) }
        if card.isReveal { return state.server.tags.contains { !state.known.contains($0) } }
        if card.isPivot { return !state.halfLoud }
        if card.isPrimer { return !state.primed && !state.access.contains("shell") }
        if card.chips && !state.access.contains("login") { return true }
        let gives = card.given + (card.daemon?.gives ?? [])
        return !gives.isEmpty && !gives.allSatisfy(state.access.contains)
    }

    // MARK: - What the player can see

    /// The deepest access held: 0 before a foothold.
    public func depth(_ state: BreachState) -> Int {
        state.access.compactMap { content.accessDefinition($0)?.depth }.max() ?? 0
    }

    public func status(_ tag: String, in state: BreachState) -> TagStatus {
        if state.known.contains(tag) { return .yes }
        guard content.tag(tag)?.isHidden ?? false else { return .no }
        // Knowing a property of the same kind settles this one.
        let kind = Self.kind(of: tag)
        return state.known.contains { Self.kind(of: $0) == kind } ? .no : .unknown
    }

    /// The password meter as the player sees it: what is left, or nil while
    /// the policy (and so its strength) is unknown.
    public func passwordLeft(_ state: BreachState) -> Int? {
        state.known.contains { Self.kind(of: $0) == "policy" } ? state.password : nil
    }

    /// The kinds of property `card` depends on that are not yet known, as
    /// the player reads them (`KERNEL`): running it is a gamble on them.
    public func gamble(_ card: BreachCard, in state: BreachState) -> [String] {
        var kinds: [String] = []
        for tag in card.neededTags + card.oneOfTags where status(tag, in: state) == .unknown {
            let kind = String(Self.kind(of: tag)).uppercased()
            if !kinds.contains(kind) { kinds.append(kind) }
        }
        return kinds
    }

    /// The server's properties as the player sees them: known ones by name,
    /// hidden ones as `?KERNEL`, and the owned neighbours.
    public func describe(_ state: BreachState) -> [String] {
        var hidden: [String] = []
        for tag in state.server.tags where !state.known.contains(tag) {
            let kind = "?" + String(Self.kind(of: tag)).uppercased()
            if !hidden.contains(kind) { hidden.append(kind) }
        }
        let owned = state.server.ownedNeighbours
        return state.known.map { content.label(tag: $0) } + hidden + ["OWNED NEIGHBOURS: \(owned)"]
    }

    /// What the breach is worth now if it ended: the deeper of the depth
    /// held and what was banked; on a trace, only what was banked.
    public func prize(of state: BreachState) -> BreachPrize? {
        let banked = state.banked.max() ?? 0
        switch state.outcome {
        case .traced:
            return banked > 0 ? content.prize(atDepth: banked) : nil
        case .rooted:
            return content.prize(atDepth: content.maxDepth)
        case .jackedOut(let depth):
            return content.prize(atDepth: max(depth, banked))
        case nil:
            return content.prize(atDepth: max(depth(state), banked))
        }
    }

    /// What how you got in leaves behind, for a breach that ended with
    /// something: a quiet one leaves a backdoor, a loud one puts the org on
    /// watch, a password got through people works across the org.
    public func aftermath(of state: BreachState) -> [String] {
        guard state.outcome != nil, state.outcome != .traced, depth(state) >= 1 else { return [] }
        var lines: [String] = []
        if state.alarm <= content.aftermath.quietAlarm { lines.append("QUIET: A BACKDOOR STAYS OPEN") }
        if state.alarm >= content.aftermath.loudAlarm { lines.append("LOUD: THE ORG IS ON WATCH") }
        if state.socialLogin && depth(state) >= 2 { lines.append("THE PASSWORD WORKS ACROSS THE ORG") }
        return lines
    }

    /// When the sysop's plan comes, as the player reads it.
    public static func when(turns: Int) -> String {
        turns == 0 ? "AFTER THIS TURN" : "IN \(turns + 1) TURNS"
    }

    public func name(_ card: CardInstance) -> String {
        content.card(card.cardID)?.name ?? card.cardID
    }

    /// A program's rules in ten words or fewer: what it needs, what it
    /// does. Built from its data, so it cannot disagree with the rules.
    public func rules(_ card: BreachCard) -> String {
        if card.isReveal { return "REVEALS THE SERVER'S HIDDEN PROPERTIES." }
        var needs = card.needed.map { content.label(access: $0) } + card.neededTags.map { content.label(tag: $0) }
        if !card.oneOfTags.isEmpty {
            needs.append(card.oneOfTags.map { content.label(tag: $0) }.joined(separator: " OR "))
        }
        if card.neededOwned > 0 { needs.append("AN OWNED NEIGHBOUR") }
        if card.needsPrimed ?? false { needs.append("A SETUP") }
        var does: [String] = []
        if !card.given.isEmpty {
            does.append("GIVES " + card.given.map { content.label(access: $0) }.joined(separator: ", ") + ".")
        }
        if let chip = card.chip, chip > 0 { does.append("PASSWORD -\(chip).") }
        if let chip = card.chipPerOwned, chip > 0 { does.append("PASSWORD -\(chip) PER NEIGHBOUR.") }
        if card.isPrimer { does.append("SETS UP A PAYLOAD THIS TURN.") }
        if card.isPivot { does.append("HALF NOISE THIS TURN.") }
        if let daemon = card.daemon {
            if let chip = daemon.chipPerTurn { does.append("RUNS: PASSWORD -\(chip) EACH TURN.") }
            if let turns = daemon.afterTurns {
                let gives = (daemon.gives ?? []).map { content.label(access: $0) }.joined(separator: ", ")
                does.append("RUNS: \(gives) AFTER \(turns) TURNS.")
            }
        }
        let needText = needs.isEmpty ? "" : "NEEDS " + needs.joined(separator: ", ") + ". "
        return needText + does.joined(separator: " ")
    }

    /// A property's kind: `kernel` for `kernel:old`.
    public static func kind(of tag: String) -> Substring {
        tag.split(separator: ":").first ?? Substring(tag)
    }

    // MARK: - Rules

    private func play(_ index: Int, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard let card = content.card(state.hand[index].cardID) else { return }
        let instance = state.hand.remove(at: index)
        let before = depth(state)
        state.energy -= card.cost
        let noise = card.loud * content.loudAlarm
        state.alarm += state.halfLoud ? noise / 2 : noise
        if card.isReveal {
            state.discardPile.append(instance)
            let found = state.server.tags.filter { !state.known.contains($0) }
            state.known += found
            events.append(.ran(card: card.name, gained: [], alarm: state.alarm))
            events.append(.revealed(found.map { content.label(tag: $0) }))
            checkAlarm(&state, &events)
            return
        }
        // A property the program depends on is found out by running it.
        let unknown = (card.neededTags + card.oneOfTags).filter { status($0, in: state) == .unknown }
        let found = state.server.tags.filter { tag in
            !state.known.contains(tag) && unknown.contains { Self.kind(of: $0) == Self.kind(of: tag) }
        }
        state.known += found
        let missing = card.neededTags.first { !state.server.has($0) }
        let noneOf = !card.oneOfTags.isEmpty && !card.oneOfTags.contains(where: state.server.has)
        if missing != nil || noneOf {
            state.discardPile.append(instance)
            let because = missing.map { "NO " + content.label(tag: $0) } ?? "WRONG SYSTEM"
            events.append(.fizzled(card: card.name, because: because, alarm: state.alarm))
            if !found.isEmpty { events.append(.revealed(found.map { content.label(tag: $0) })) }
            checkAlarm(&state, &events)
            return
        }
        // In the region breach a region's access comes only from breaking its
        // lock; a program still gives the rest (FILES, HASHES).
        let gained = card.given.filter { !state.access.contains($0) && !regionGuards($0, in: state) }
        state.access += gained
        if card.isSocial && gained.contains("login") { state.socialLogin = true }
        events.append(.ran(card: card.name, gained: gained.map { content.label(access: $0) }, alarm: state.alarm))
        if !found.isEmpty { events.append(.revealed(found.map { content.label(tag: $0) })) }
        if card.needsPrimed ?? false { state.primed = false }
        if card.isPrimer {
            state.primed = true
            events.append(.primed(card: card.name))
        }
        if card.isPivot {
            state.halfLoud = true
            events.append(.pivoted)
        }
        let chip = (card.chip ?? 0) + (card.chipPerOwned ?? 0) * state.server.ownedNeighbours
        if chip > 0 { self.chip(chip, by: card.name, &state, &events) }
        // A daemon that waits breaks its locks when its time is up, not now.
        if isRegionBreach(state) && card.daemon?.afterTurns == nil { hitRegions(card, &state, &events) }
        if card.daemon != nil {
            state.daemons.append(BreachDaemon(card: instance, turnsLeft: card.daemon?.afterTurns))
            events.append(.installed(card: card.name))
        } else {
            state.discardPile.append(instance)
        }
        reached(from: before, &state, &events)
        checkAlarm(&state, &events)
    }

    /// Takes strength off the password; at nothing, it gives LOGIN.
    func chip(_ amount: Int, by name: String, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard !state.access.contains("login") else { return }
        state.password = max(0, state.password - amount)
        events.append(.chipped(by: name, amount: amount, left: passwordLeft(state)))
        syncPasswordRegion(&state)
        if state.password == 0 {
            state.access.append("login")
            events.append(.passwordCracked)
            if let region = passwordRegion(state) { events.append(.regionTaken(region: region.name)) }
        }
    }

    /// A new depth: its prize, banked if it banks, the sysop takes notice;
    /// the bottom of the chain ends the breach.
    func reached(from before: Int, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        let now = depth(state)
        guard now > before, !state.isOver else { return }
        learn(upTo: now, &state, &events)
        for prize in content.prizes where prize.depth > before && prize.depth <= now {
            events.append(.reachedDepth(prize.depth, prize: prize.name))
            if prize.banked && !state.banked.contains(prize.depth) {
                state.banked.append(prize.depth)
                events.append(.banked(prize: prize.name))
            }
        }
        if now >= content.maxDepth {
            state.outcome = .rooted
            events.append(.ended(.rooted, prize: prize(of: state)?.name))
            finish(&state, &events)
            return
        }
        escalate(above: before, &state, &events)
    }

    /// Going deeper than ever before shows more of the server's hardware.
    private func learn(upTo depth: Int, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        let before = state.deepest
        guard depth > before else { return }
        state.deepest = depth
        let learned = serverSpecs(state).filter { spec in
            guard let kind = spec.kind else { return false }
            let shows = content.serverRig.depth(of: kind)
            return shows > before && shows <= depth && spec.line.value != nil
        }
        if !learned.isEmpty { events.append(.specsLearned(learned.map(\.line.text))) }
    }

    /// A new depth wakes harsher moves: the sysop switches its plan to one
    /// of them, but its clock keeps running, so going deeper never dodges a
    /// move that is due.
    private func escalate(above before: Int, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        let depth = depth(state)
        let woken = content.sysop.intents.filter {
            $0.minDepth > before && $0.minDepth <= depth && sysopMoveMatters($0, in: state)
        }
        guard let intent = state.rng.pick(woken) else { return }
        state.sysopPlan = intent
        events.append(.sysopPlans(intent.label, inTurns: state.sysopIn))
    }

    func checkAlarm(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        guard !state.isOver, state.alarm >= content.alarm.max else { return }
        state.outcome = .traced
        events.append(.ended(.traced, prize: prize(of: state)?.name))
    }

    /// The aftermath of a breach that ended with something.
    func finish(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        let lines = aftermath(of: state)
        if !lines.isEmpty { events.append(.aftermath(lines)) }
    }

    private func endTurn(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        // The whole hand goes, so the deck cycles every turn or two; the
        // region breach keeps it.
        if !isRegionBreach(state) {
            let count = state.hand.count
            state.discardPile += state.hand
            state.hand = []
            events.append(.handDiscarded(count: count))
        }
        runDaemons(&state, &events)
        guard !state.isOver else { return }
        state.primed = false
        state.halfLoud = false
        if state.sysopIn > 0 {
            state.sysopIn -= 1
        } else if let intent = state.sysopPlan {
            act(intent, &state, &events)
            checkAlarm(&state, &events)
            guard !state.isOver else { return }
            plan(&state, &events)
        }
        if windowCloses(state) {
            closeWindow(&state, &events)
            return
        }
        startTurn(&state, &events)
    }

    /// Each running program does its turn's work. One that has done its
    /// job leaves RAM for the discard pile.
    private func runDaemons(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        var running: [BreachDaemon] = []
        for var daemon in state.daemons {
            guard !state.isOver, let card = content.card(daemon.cardID), let spec = card.daemon else { continue }
            var done = false
            if isRegionBreach(state) && !spec.turnHits.isEmpty { hitRegions(spec.turnHits, by: card, &state, &events) }
            if let chip = spec.chipPerTurn {
                self.chip(chip, by: card.name, &state, &events)
                done = state.access.contains("login")
            }
            if let turns = daemon.turnsLeft {
                daemon.turnsLeft = max(0, turns - 1)
                if turns <= 1 {
                    // Its time is up: it gives what it holds, or, with its access gone, unloads.
                    let before = depth(state)
                    if isRegionBreach(state) {
                        // Its time is up: it breaks the locks it was waiting on.
                        let heldBefore = heldRegions(state)
                        var hits: [BreachEvent] = []
                        hitRegions(card, &state, &hits)
                        let broken = heldRegions(state).filter { !heldBefore.contains($0) }
                        let hitNames = hits.compactMap {
                            if case .regionHit(let region, _, _, _) = $0 { region } else { nil }
                        }
                        events.append(.daemonFired(card: card.name, gained: broken.isEmpty ? hitNames : broken))
                        events += hits
                        state.discardPile.append(daemon.card)
                        continue
                    }
                    let ready = card.needed.allSatisfy(state.access.contains)
                    let gained = ready ? (spec.gives ?? []).filter { !state.access.contains($0) } : []
                    state.access += gained
                    events.append(.daemonFired(card: card.name, gained: gained.map { content.label(access: $0) }))
                    reached(from: before, &state, &events)
                    done = true
                }
            }
            if done { state.discardPile.append(daemon.card) } else { running.append(daemon) }
        }
        state.daemons = running
    }

    private func act(_ intent: BreachIntent, _ state: inout BreachState, _ events: inout [BreachEvent]) {
        state.alarm += intent.alarm ?? 0
        let guarded = guardedAccess(intent, in: state)
        let removed = (intent.removes ?? []).filter { state.access.contains($0) && !guarded.contains($0) }
        state.access.removeAll { removed.contains($0) }
        // A new password: the meter is full again.
        if intent.resetsPassword ?? false { state.password = state.passwordMax }
        let lost = resetRegions(removed, &state)
        if let from = intent.patches, let into = intent.to, let index = state.server.tags.firstIndex(of: from) {
            state.server.tags[index] = into
            // The player learns of the patch only if they knew the old
            // property: a patch is not a free scan.
            if let known = state.known.firstIndex(of: from) { state.known[known] = into }
        }
        events.append(.sysopActs(intent.label, removed: removed.map { content.label(access: $0) }, alarm: state.alarm))
        for region in lost { events.append(.regionLost(region: region)) }
        if let guardian = guardName(state) {
            for access in guarded {
                guard let region = regionList.first(where: { $0.access == access }) else { continue }
                events.append(.regionGuarded(region: region.name, by: guardian))
            }
        }
    }

    /// The sysop's next move, from those the depth has woken; and its clock
    /// starts over.
    private func plan(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        let depth = depth(state)
        let woken = content.sysop.intents.filter { $0.minDepth <= depth }
        let harsh = woken.filter { $0.minDepth > 0 && sysopMoveMatters($0, in: state) }
        guard let intent = state.rng.pick(harsh.isEmpty ? woken : harsh) else { return }
        state.sysopPlan = intent
        state.sysopIn = max(0, (content.role(state.server.roleID)?.sysopEvery ?? 1) - 1)
        events.append(.sysopPlans(intent.label, inTurns: state.sysopIn))
    }

    private func startTurn(_ state: inout BreachState, _ events: inout [BreachEvent]) {
        state.turn += 1
        if isRegionBreach(state) {
            startRegionTurn(&state, &events)
            return
        }
        state.energy = content.energy
        events.append(.turnStarted(turn: state.turn, energy: state.energy))
        var drawn: [String] = []
        while state.hand.count < content.handSize {
            if state.drawPile.isEmpty {
                guard !state.discardPile.isEmpty else { break }
                var pile = state.discardPile
                state.discardPile = []
                state.rng.shuffle(&pile)
                state.drawPile = pile
                if !drawn.isEmpty { events.append(.drew(cards: drawn)) }
                drawn = []
                events.append(.reshuffled(count: pile.count))
            }
            let card = state.drawPile.removeFirst()
            state.hand.append(card)
            drawn.append(name(card))
        }
        if !drawn.isEmpty { events.append(.drew(cards: drawn)) }
    }
}
