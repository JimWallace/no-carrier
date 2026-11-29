import CarrierCore

extension ContractPhase {
    /// The phase in the one line the CI smoke test reads.
    var screenName: String {
        switch self {
        case .map: "MAP"
        case .fight: "FIGHT"
        case .accessChoice: "ACCESS CHOICE"
        case .reward: "REWARD"
        case .upgrade: "UPGRADE"
        case .over(let outcome): "OVER \(outcome.rawValue.uppercased())"
        }
    }

    /// The battle is on screen in these phases, the planning desk in the
    /// others; crossing between them dials in or hangs up.
    var showsBattle: Bool {
        switch self {
        case .fight, .accessChoice: true
        default: false
        }
    }
}

extension CrackRunPhase {
    /// The phase in the one line the CI smoke test reads.
    var screenName: String {
        switch self {
        case .cracking: "CRACKING"
        case .reward: "REWARD"
        case .won: "WON"
        case .lost: "LOST"
        }
    }
}
