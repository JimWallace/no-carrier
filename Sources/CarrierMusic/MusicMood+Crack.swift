public import CarrierCore

extension MusicMood {
    /// The crack: the alarm is the stress; the depth grows with the servers
    /// cracked in the run and the first guess on this one; the blow to come
    /// is a line one HOLD from dropping. It plays the crack's style.
    public static func crack(_ state: CrackRunState, content: CrackContent) -> MusicMood {
        switch state.phase {
        case .cracking(let crack):
            let depth = state.round + (crack.guesses.isEmpty ? 0 : 1)
            let max = content.alarm.max
            return MusicMood(
                stress: percent(crack.alarm, of: max), depth: depth,
                imminent: !crack.isOver && crack.alarm + content.alarm.hold >= max, context: .crack)
        case .reward: return MusicMood(stress: 0, depth: state.round, scene: .between, context: .crack)
        case .won: return MusicMood(stress: 0, depth: 3, scene: .won, context: .crack)
        case .lost:
            let loggedOut = state.lastCrack?.outcome == .loggedOut
            return MusicMood(stress: 0, depth: 0, scene: loggedOut ? .gone : .lost, context: .crack)
        }
    }
}

extension MusicCue {
    /// The phrases for one action's events, in order.
    public static func crack(_ events: [CrackRunEvent]) -> [MusicCue] {
        events.compactMap { event in
            switch event {
            case .crack(.placed), .crack(.swapped), .crack(.turned): .tick
            case .crack(.probed), .crack(.learned): .blip
            case .crack(.guessed): .knock
            case .crack(.held): .knock
            case .crack(.scrambled), .crack(.rotated), .crack(.shifted): .glitch
            case .crack(.ended(.cracked)): .crack
            case .crack(.ended(.traced)): .collapse
            case .crack(.ended(.loggedOut)): .jackOut
            case .won: .resolve
            default: nil
            }
        }
    }
}
