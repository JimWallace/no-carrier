/// A program in the breach. It needs some access and some properties of
/// the server, and gives more access. It costs energy and makes noise.
public struct BreachCard: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var cost: Int
    /// Noise: each point adds `loudAlarm` to the alarm.
    public var loud: Int
    /// Access the player must hold.
    public var needs: [String]?
    /// Properties the server must have, all of them.
    public var needsTags: [String]?
    /// Properties the server must have, at least one of them.
    public var anyTags: [String]?
    /// Access it gives.
    public var gives: [String]?
    /// It reveals the server's hidden properties.
    public var reveals: Bool?

    public var needed: [String] { needs ?? [] }
    public var neededTags: [String] { needsTags ?? [] }
    public var oneOfTags: [String] { anyTags ?? [] }
    public var given: [String] { gives ?? [] }
    public var isReveal: Bool { reveals ?? false }
}
