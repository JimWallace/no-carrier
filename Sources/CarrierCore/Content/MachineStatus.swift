/// A status a card leaves on the machine (the `machineStatus` flag), shown
/// on the fight screen's STATUS line: CORE DUMP after OVERFLOW. It works
/// like a daemon's passive until it expires.
public struct MachineStatus: Codable, Sendable, Equatable {
    /// Upper case, short enough for the STATUS line.
    public var name: String
    public var passive: Passive
    public var until: StatusDuration

    public init(name: String, passive: Passive, until: StatusDuration) {
        self.name = name
        self.passive = passive
        self.until = until
    }
}

/// When a `MachineStatus` goes away.
public enum StatusDuration: String, Codable, Sendable {
    /// After the next exploit card resolves (not the card that set it).
    case nextExploit
    /// When the next turn starts, so it lasts through the ICE phase.
    case turn
    /// When the fight ends.
    case fight

    /// The words a card's rules use.
    public var label: String {
        switch self {
        case .nextExploit: "UNTIL YOUR NEXT EXPLOIT"
        case .turn: "UNTIL YOUR NEXT TURN"
        case .fight: "FOR THE FIGHT"
        }
    }
}
