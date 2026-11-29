public import CarrierCore

extension MusicMood {
    /// The breach: the alarm is the stress, the access depth the depth, and
    /// a harsh sysop move due after this turn is the blow to come.
    public static func breach(_ state: BreachState, engine: BreachEngine) -> MusicMood {
        let scene: MusicScene =
            switch state.outcome {
            case nil: .playing
            case .rooted: .won
            case .traced: .lost
            case .jackedOut: .gone
            }
        let harsh = state.sysopPlan.map(Self.isHarsh) ?? false
        return MusicMood(
            stress: percent(state.alarm, of: engine.content.alarm.max), depth: engine.depth(state),
            imminent: !state.isOver && harsh && state.sysopIn == 0, scene: scene)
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
            case .ended(.traced, _): .collapse
            case .ended(.jackedOut, _): .jackOut
            default: nil
            }
        }
    }
}
