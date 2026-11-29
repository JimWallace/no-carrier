/// One generated server: what it is, and what is true of it. The player
/// knows `known`; the rest of `tags` is hidden until revealed.
public struct BreachServer: Codable, Sendable, Equatable {
    public let roleID: String
    public let name: String
    public let osID: String
    /// Every property that is true of it, in a fixed order.
    public internal(set) var tags: [String]
    /// Servers next to this one the player owns.
    public let ownedNeighbours: Int
    /// Its hardware and owner, when drawn.
    public internal(set) var rig: BreachServerRig?

    public init(
        roleID: String, name: String, osID: String, tags: [String], ownedNeighbours: Int = 0,
        rig: BreachServerRig? = nil
    ) {
        self.rig = rig
        self.roleID = roleID
        self.name = name
        self.osID = osID
        self.tags = tags
        self.ownedNeighbours = ownedNeighbours
    }

    public func has(_ tag: String) -> Bool { tags.contains(tag) }
}
