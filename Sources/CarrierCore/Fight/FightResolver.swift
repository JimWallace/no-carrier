/// Works one action through a mutable copy of the fight, collecting events.
/// The engine creates one per action and keeps the result.
struct FightResolver {
    var fight: FightState
    let content: ContentPack
    /// The tuning of the fight's RuleSet.
    let tuning: Tuning
    /// The mechanic flags of the fight's RuleSet.
    let flags: FlagSet
    private(set) var events: [Event] = []
    /// CORE DUMP and the like: `nextExploit` statuses the exploit being
    /// played will use up, unless it sets them again.
    var expiringStatuses: [String] = []
    /// CLOAK's reduction as it stood when the ICE phase began, so a WATCHDOG
    /// that purges CLOAK mid-phase cannot raise a TRACE past what the
    /// telegraph showed.
    var lockedTraceReduction: Int?

    init(fight: FightState, content: ContentPack, rules: RuleSet) {
        self.fight = fight
        self.content = content
        tuning = rules.tuning
        flags = rules.flags
    }

    mutating func emit(_ event: Event) {
        events.append(event)
    }

    var usedRAM: Int {
        fight.daemons.reduce(0) { $0 + (content.card($1.cardID)?.daemon?.ram ?? 0) }
    }

    var passives: [Passive] {
        let running = fight.daemons.flatMap { content.card($0.cardID)?.daemon?.passives ?? [] }
        return running + (flags[.machineStatus] ? fight.statuses.map(\.passive) : [])
    }

    var exploitBonus: Int {
        passives.reduce(0) { total, passive in
            if case .exploitBonus(let amount) = passive { return total + amount }
            return total
        }
    }

    var iceTraceReduction: Int {
        if let lockedTraceReduction { return lockedTraceReduction }
        return passives.reduce(0) { total, passive in
            if case .iceTraceReduction(let amount) = passive { return total + amount }
            return total
        }
    }

    var cpuTier: CPUTierTuning {
        tuning.cpuTier(fight.machine.cpu.tier)
            ?? CPUTierTuning(tier: fight.machine.cpu.tier, intentsPerTurn: 1, attackBonus: 0)
    }

    // MARK: - Ending the fight

    /// Ends the fight once, with the first outcome that applies.
    mutating func end(_ outcome: FightOutcome) {
        guard fight.outcome == nil else { return }
        fight.outcome = outcome
        emit(.fightEnded(outcome: outcome))
    }

    /// Checks the three ways a fight ends on its own. Capture wins a tie:
    /// the node falls before the trace completes.
    mutating func checkForEnd() {
        guard fight.outcome == nil else { return }
        if fight.currentLayerIndex == nil, var transfer = fight.transfer {
            // A TARGET is not captured: breaching it starts the copy.
            if !transfer.started {
                transfer.started = true
                fight.transfer = transfer
                emit(.transferStarted(totalMB: transfer.totalMB))
            }
        } else if fight.currentLayerIndex == nil {
            emit(.nodeCaptured)
            end(.captured)
        }
        guard fight.outcome == nil else { return }
        if fight.integrity <= 0 {
            end(.flatlined)
        } else if fight.trace >= tuning.trace.max {
            end(.traced)
        }
    }

    /// LOGOUT (kickoff §4): the node is unchanged and Trace goes up. If that
    /// fills Trace, the line drops instead: NO CARRIER.
    mutating func logout() {
        emit(.loggedOut)
        changeTrace(by: tuning.trace.logout)
        end(fight.trace >= tuning.trace.max ? .traced : .loggedOut)
    }

    // MARK: - Shared rules

    /// Changes Trace, never below zero. A change that moves nothing (SPOOF
    /// at zero) emits nothing.
    mutating func changeTrace(by delta: Int) {
        let total = max(0, fight.trace + delta)
        let applied = total - fight.trace
        guard applied != 0 else { return }
        fight.trace = total
        emit(.traceChanged(by: applied, total: total))
    }

    mutating func gainProxy(_ amount: Int) {
        fight.proxy += amount
        emit(.proxyGained(amount: amount, total: fight.proxy))
    }

    /// Draws up to `count` cards. An empty draw pile takes the shuffled
    /// discard pile; a full hand stops the draw.
    mutating func draw(_ count: Int) {
        var drawn: [String] = []
        for _ in 0..<max(0, count) {
            if fight.hand.count >= fight.rig.maxHandSize {
                if !drawn.isEmpty { emit(.cardsDrawn(cardIDs: drawn)) }
                drawn = []
                emit(.handFull)
                break
            }
            if fight.drawPile.isEmpty {
                guard !fight.discardPile.isEmpty else { break }
                if !drawn.isEmpty { emit(.cardsDrawn(cardIDs: drawn)) }
                drawn = []
                var pile = fight.discardPile
                fight.discardPile = []
                fight.rng.shuffle(&pile)
                fight.drawPile = pile
                emit(.deckReshuffled(count: pile.count))
            }
            let card = fight.drawPile.removeFirst()
            fight.hand.append(card)
            drawn.append(card.cardID)
        }
        if !drawn.isEmpty { emit(.cardsDrawn(cardIDs: drawn)) }
    }

    mutating func newCard(_ cardID: String) -> CardInstance {
        defer { fight.nextUID += 1 }
        return CardInstance(uid: fight.nextUID, cardID: cardID)
    }
}
