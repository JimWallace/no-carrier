/// A server's hardware and owner, drawn once (`BreachRigGenerator` in
/// `CarrierGen`). It explains the server; no rule reads it.
public struct BreachServerRig: Codable, Sendable, Equatable {
    public let org: String
    public let host: String
    public let cpu: String
    public let ramMB: Int
    public let line: String

    public init(org: String, host: String, cpu: String, ramMB: Int, line: String) {
        self.org = org
        self.host = host
        self.cpu = cpu
        self.ramMB = ramMB
        self.line = line
    }
}
