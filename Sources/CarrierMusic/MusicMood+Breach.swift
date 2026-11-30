public import CarrierCore

extension MusicMood {
    /// The breach: the alarm is the stress, the access depth the depth, and
    /// a sysop move due after this turn that would hurt is the blow to come.
    public static func breach(
        _ state: BreachState, engine: BreachEngine, moods: MusicMoodThresholds
    ) -> MusicMood {
        let scene: MusicScene =
            switch state.outcome {
            case nil: .playing
            case .rooted: .won
            case .traced, .timeUp: .lost
            case .jackedOut: .gone
            }
        let max = engine.content.alarm.max
        let threat = state.sysopPlan.map { threatens($0, state, max: max, blowFrom: moods.blowFromPercent) } ?? false
        return MusicMood(
            stress: percent(state.alarm, of: max), depth: engine.depth(state),
            imminent: !state.isOver && threat && state.sysopIn == 0, scene: scene, context: .breach)
    }

    /// A move that would hurt now: it takes access the player holds, patches
    /// the server, or pushes the alarm to `blowFrom` percent.
    public static func threatens(
        _ intent: BreachIntent, _ state: BreachState, max: Int, blowFrom: Int
    ) -> Bool {
        let takes = (intent.removes ?? []).contains { state.access.contains($0) }
        let loud = percent(state.alarm + (intent.alarm ?? 0), of: max) >= blowFrom
        return takes || loud || intent.patches != nil
    }

    /// A move that takes access, patches, or traces hard; not one that
    /// only watches.
    static func isHarsh(_ intent: BreachIntent) -> Bool {
        !(intent.removes ?? []).isEmpty || intent.patches != nil || (intent.alarm ?? 0) >= 10
    }
}

extension MusicCue {
    /// The phrases for one action's events, in order.
    public static func breach(_ events: [BreachEvent], content: BreachContent) -> [MusicCue] {
        events.compactMap { event in
            switch event {
            case .ran(_, let gained, _): gained.isEmpty ? nil : .blip
            case .chipped: .blip
            case .fizzled: .glitch
            case .passwordCracked: .crack
            case .reachedDepth(let depth, _): depth < content.maxDepth ? .depth : nil
            case .sysopActs(let label, _, _):
                content.sysop.intents.first { $0.label == label }.map(MusicMood.isHarsh) ?? true ? .strike : .knock
            case .ended(.rooted, _): .resolve
            case .ended(.traced, _), .ended(.timeUp, _): .collapse
            case .ended(.jackedOut, _): .jackOut
            default: nil
            }
        }
    }
}
