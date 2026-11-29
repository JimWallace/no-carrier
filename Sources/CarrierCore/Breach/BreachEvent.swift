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
        case .aftermath(let lines): lines.joined(separator: ". ")
        case .ended(.rooted, let prize): "ROOT ACCESS. " + (prize ?? "")
        case .ended(.jackedOut, let prize): "JACKED OUT WITH " + (prize ?? "NOTHING")
        case .ended(.traced, let prize): "LINE TRACED. KEPT " + (prize ?? "NOTHING")
        case .rejected(let reason): "?" + reason.label
        }
    }
}
