public import CarrierCore

extension MusicMood {
    /// The contract. On the map the stress is the trace or the alert,
    /// whichever is nearer its limit, and the depth the share of the network
    /// that is the player's. In a fight the stress is the trace, raised as
    /// the integrity falls, and the depth the layers breached.
    public static func contract(_ state: ContractState, moods: MusicMoodThresholds) -> MusicMood {
        let tuning = state.rules.tuning
        let trace = percent(state.trace, of: tuning.trace.max)
        let alert = percent(state.alert, of: tuning.network.alert.max)
        switch state.phase {
        case .map:
            let nodes = state.network.nodes
            let owned = nodes.count(where: \.isFoothold)
            let depth = percent(owned, of: max(1, nodes.count)) * 4 / 100
            let stress = max(trace, alert)
            return MusicMood(
                stress: stress, depth: depth, imminent: stress >= moods.imminentFrom, context: .map)
        case .fight(_, let fight, _), .accessChoice(_, let fight, _):
            let breached = fight.machine.layers.count(where: \.isBreached)
            let hurt = 100 - percent(fight.integrity, of: max(1, fight.rig.maxIntegrity))
            let stress = max(percent(fight.trace, of: tuning.trace.max), hurt)
            let context: MusicContext = fight.machine.role == .neutral ? .fight : .sysop
            return MusicMood(
                stress: stress, depth: 1 + breached, imminent: stress >= moods.imminentFrom, context: context)
        case .upgrade, .reward:
            return MusicMood(stress: max(trace, alert) / 2, depth: 1, scene: .between, context: .map)
        case .over(let outcome):
            let scene: MusicScene =
                switch outcome {
                case .won: .won
                case .flatlined, .traced, .entryLost: .lost
                case .jackedOut: .gone
                }
            return MusicMood(stress: 0, depth: 0, scene: scene, context: .map)
        }
    }
}

extension MusicCue {
    /// The phrases for one action's events, in order.
    public static func contract(_ events: [ContractEvent]) -> [MusicCue] {
        events.compactMap { event in
            switch event {
            case .fight(let fight): Self.fight(fight)
            case .nodeCaptured: .depth
            case .accessGained: .blip
            case .sysopActed: .strike
            case .sysopFizzled: .glitch
            case .nodeLost, .accessRevoked: .strike
            case .contractEnded(.won): .resolve
            case .contractEnded(.traced), .contractEnded(.flatlined), .contractEnded(.entryLost): .collapse
            case .contractEnded(.jackedOut), .jackedOut: .jackOut
            default: nil
            }
        }
    }

    private static func fight(_ event: Event) -> MusicCue? {
        switch event {
        case .cardPlayed: .blip
        case .cardHadNoEffect: .glitch
        case .layerBreached: .crack
        case .attackResolved(_, let lost, _): lost > 0 ? .strike : .knock
        case .malwareInjected: .glitch
        default: nil
        }
    }
}
