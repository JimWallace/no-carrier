/// The words a terminal prints around the events: a card's flavor line,
/// and what changed on the machine after an action (a port opens, an
/// account falls, new files come into view). Every frontend uses these, so
/// they say the same thing. They are derived from the states, not events:
/// the golden transcripts do not see them.
public enum FightNarration {
    /// The card's flavor line with `{user}` and `{host}` filled in from
    /// `fight`, the state before the card ran, or nil when it has none.
    public static func flavor(of card: CardDefinition, in fight: FightState, flags: FlagSet) -> String? {
        guard let flavor = card.flavor else { return nil }
        let user = fight.targetUser(flags: flags) ?? SystemWords.unknownUser
        return
            flavor
            .replacing("{user}", with: user)
            .replacing("{host}", with: fight.machine.hostname)
    }

    /// What changed on the machine between two states, one line each.
    public static func changes(
        from before: FightState, to after: FightState, content: ContentPack, flags: FlagSet
    ) -> [String] {
        var lines: [String] = []
        let opened = after.openServices(content: content)
        for service in opened.dropFirst(before.openServices(content: content).count) {
            lines.append("PORT \(service) OPEN")
        }
        for kind in [LayerKind.auth, .kernel] {
            let old = before.readout(of: kind, content: content, flags: flags)
            let new = after.readout(of: kind, content: content, flags: flags)
            if let new, new != old { lines.append("\(kind.label): \(new)") }
        }
        let wasOpen = before.openServices(content: content).count
        if opened.count < wasOpen, let new = after.readout(of: .firewall, content: content, flags: flags) {
            // HARDEN can close ports again.
            lines.append("FIREWALL: \(new)")
        }
        let seen = before.visibleFiles(content: content, flags: flags)
        let fresh = after.visibleFiles(content: content, flags: flags).filter { !seen.contains($0) }
        if !fresh.isEmpty { lines.append("NEW FILES: " + fresh.joined(separator: " ")) }
        return lines
    }
}
