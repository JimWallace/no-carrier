/// A machine's security layers, outermost first (kickoff §4).
public enum LayerKind: String, Codable, Sendable, CaseIterable {
    case firewall
    case auth
    case kernel

    public var label: String { rawValue.uppercased() }

    /// For a tight line: `FW`, `AUTH`, `KERN`.
    public var shortLabel: String {
        switch self {
        case .firewall: "FW"
        case .auth: "AUTH"
        case .kernel: "KERN"
        }
    }
}
