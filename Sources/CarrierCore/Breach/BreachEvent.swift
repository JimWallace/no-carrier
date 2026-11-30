/// Everything that happens in a breach, in order. A frontend renders these.
public enum BreachEvent: Codable, Sendable, Equatable {
    case started(server: String, role: String)
    case turnStarted(turn: Int, energy: Int)
    case drew(cards: [String])
    case reshuffled(count: Int)
    /// A program ran and gave this access (labels), adding this much alarm.
    case ran(card: String, gained: [String], alarm: Int)
    /// A program ran but a hidden property was against it.
    case fizzled(card: String, because: String, alarm: Int)
    /// Hidden properties found out.
    case revealed([String])
    /// Specs of the server's hardware the player has just learned.
    case specsLearned([String])
    /// The end of the turn sent the whole hand to the discard pile.
    case handDiscarded(count: Int)
    /// The chain reached a new depth; jacking out now is worth this prize.
    case reachedDepth(Int, prize: String)
    /// A prize kept whatever happens next.
    case banked(prize: String)
    /// The sysop's next move and how many ends of turn away it is.
    case sysopPlans(String, inTurns: Int)
    /// The sysop acted: the access it took away, and the alarm now.
    case sysopActs(String, removed: [String], alarm: Int)
    /// The password lost strength (`left` of `of`, nil while unknown).
    case chipped(by: String, amount: Int, left: Int?)
    case passwordCracked
    case primed(card: String)
    /// A program started running in RAM.
    case installed(card: String)
    /// A running program finished its wait and gave access.
    /// A daemon finished: it gave `gained`, or, empty, its access was gone.
    case daemonFired(card: String, gained: [String])
    case pivoted
    // The region breach (addendum 05).
    /// A region's rule came into force.
    case ruleRevealed(region: String, rule: String, text: String)
    /// A program went into a region with this power.
    case programRun(uid: Int, card: String, region: String, power: Int)
    /// A HONEYPOT deleted the program as it arrived.
    case trapSprung(card: String, region: String)
    case programDeleted(uid: Int, name: String, region: String)
    /// The sysop's plan for the end of this turn: card and region, in order.
    case sysopWillPlay([String])
    /// The sysop played a card (into a region, or none).
    case sysopPlays(card: String, region: String?)
    case iceUp(uid: Int, card: String, region: String, power: Int)
    case iceDeleted(uid: Int, name: String, region: String)
    /// The player took an ICE; it plays for them now.
    case iceStolen(uid: Int, name: String, region: String)
    case weakened(region: String, amount: Int)
    case trapSet(region: String)
    case grew(uid: Int, name: String, region: String, power: Int)
    /// A sysop trait was found: by firing, by intel or by FINGERPRINT.
    case traitFound(name: String, text: String, how: String)
    /// A known trait fired again.
    case traitFired(name: String)
    /// The sysop's rig numbers just learned, as its panel shows them.
    case rigLearned([String])
    /// A card promised energy for the next turn.
    case energyBanked(amount: Int)
    /// A card lowered the alarm.
    case alarmScrubbed(amount: Int)
    /// A card cut the sysop's cards in a region.
    case sysopWeakened(region: String, amount: Int)
    /// The connection window closed with these regions held.
    case windowClosed(held: [String], needed: Int)
    /// What how you got in left behind.
    case aftermath([String])
    case ended(BreachOutcome, prize: String?)
    case rejected(BreachRejectReason)

    /// One log line, in the terminal voice.
    public var line: String {
        switch self {
        case .started(let server, let role): "\(role): \(server)"
        case .turnStarted(let turn, let energy): "-- TURN \(turn): ENERGY \(energy)"
        case .drew(let cards): "DRAW " + cards.joined(separator: ", ")
        case .reshuffled(let count): "RESHUFFLE \(count) CARDS"
        case .ran(let card, let gained, let alarm):
            gained.isEmpty
                ? "\(card). ALARM \(alarm)" : "\(card): " + gained.joined(separator: ", ") + ". ALARM \(alarm)"
        case .fizzled(let card, let because, let alarm): "\(card) FAILS: \(because). ALARM \(alarm)"
        case .revealed(let tags): "FOUND: " + tags.joined(separator: ", ")
        case .handDiscarded(let count): "DISCARD \(count)"
        case .reachedDepth(_, let prize): "JACK OUT NOW FOR \(prize)"
        case .banked(let prize): "\(prize) BANKED"
        case .sysopPlans(let plan, let turns): "SYSOP: \(plan) " + BreachEngine.when(turns: turns)
        case .sysopActs(let plan, let removed, let alarm):
            removed.isEmpty
                ? "SYSOP \(plan). ALARM \(alarm)"
                : "SYSOP \(plan): LOST " + removed.joined(separator: ", ") + ". ALARM \(alarm)"
        case .chipped(let by, let amount, let left):
            "\(by): PASSWORD -\(amount)" + (left.map { ", \($0) LEFT" } ?? "")
        case .passwordCracked: "PASSWORD CRACKED: LOGIN"
        case .primed(let card): "\(card): SET UP. FIRE THIS TURN"
        case .installed(let card): "\(card) RUNNING"
        case .daemonFired(let card, let gained):
            "\(card): " + (gained.isEmpty ? "ACCESS GONE, UNLOADED" : gained.joined(separator: ", "))
        case .specsLearned(let lines): "LEARNED: " + lines.joined(separator: ", ")
        case .pivoted: "PIVOT: HALF NOISE THIS TURN"
        case .ruleRevealed(let region, let rule, let text): "\(region) IS \(rule): \(text)"
        case .programRun(_, let card, let region, let power): "\(card) \(power) INTO \(region)"
        case .trapSprung(let card, let region): "HONEYPOT IN \(region) DELETES \(card)"
        case .programDeleted(_, let name, let region): "\(name) IN \(region) DELETED"
        // The board shows the sysop's next moves; the log stays quiet.
        case .sysopWillPlay: ""
        case .sysopPlays(let card, let region): "SYSOP PLAYS \(card)" + (region.map { " INTO \($0)" } ?? "")
        case .iceUp(_, let card, let region, let power): "SYSOP: \(card) \(power) INTO \(region)"
        case .iceDeleted(_, let name, let region): "\(name) IN \(region) DELETED"
        case .iceStolen(_, let name, let region): "\(name) IN \(region) IS YOURS"
        case .weakened(let region, let amount): "YOUR PROGRAMS IN \(region) -\(amount)"
        case .trapSet(let region): "HONEYPOT SET IN \(region)"
        case .grew(_, let name, let region, let power): "\(name) IN \(region) GROWS TO \(power)"
        case .traitFound(let name, let text, let how): "SYSOP TRAIT FOUND (\(how)): \(name). \(text)"
        case .traitFired(let name): "SYSOP TRAIT: \(name)"
        case .rigLearned(let lines): "SYSOP RIG: " + lines.joined(separator: ", ")
        case .energyBanked(let amount): "+\(amount) ENERGY NEXT TURN"
        case .alarmScrubbed(let amount): "ALARM -\(amount)"
        case .sysopWeakened(let region, let amount): "SYSOP CARDS IN \(region) -\(amount)"
        case .windowClosed(let held, let needed):
            "LAST TURN OVER. HELD \(held.count), NEEDED \(needed): "
                + (held.isEmpty ? "NONE" : held.joined(separator: ", "))
        case .aftermath(let lines): lines.joined(separator: ". ")
        case .ended(.rooted, let prize): "ROOT ACCESS. " + (prize ?? "")
        case .ended(.jackedOut, let prize): "JACKED OUT WITH " + (prize ?? "NOTHING")
        case .ended(.traced, let prize): "LINE TRACED. KEPT " + (prize ?? "NOTHING")
        case .ended(.timeUp(let held), let prize): "TIME UP. HELD \(held). KEPT " + (prize ?? "NOTHING")
        case .rejected(let reason): "?" + reason.label
        }
    }
}
