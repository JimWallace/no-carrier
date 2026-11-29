package import CarrierCore

/// The terminal's log lines around a fight's events: the flavor line under
/// a card that runs, what changed on the machine after the action, and the
/// `LS` listing. Both sessions use it, so a sandbox fight and a contract
/// fight read the same.
package enum FightLog {
    /// The flavor line for an event, when it is a card that ran. `before`
    /// is the fight as it stood before the action.
    package static func flavor(
        after event: Event, before: FightState?, content: ContentPack, flags: FlagSet
    ) -> String? {
        guard case .cardPlayed(let cardID, _) = event, let before, let card = content.card(cardID) else {
            return nil
        }
        return FightNarration.flavor(of: card, in: before, flags: flags)
    }

    /// What `LS` prints: the files in view, or why there are none.
    package static func listing(_ fight: FightState, content: ContentPack, flags: FlagSet) -> [String] {
        let files = fight.visibleFiles(content: content, flags: flags)
        guard !files.isEmpty else { return ["NOTHING IN VIEW. BREACH THE FIREWALL."] }
        return files
    }
}
