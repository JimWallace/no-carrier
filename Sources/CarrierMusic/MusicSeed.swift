public import CarrierCore

/// Where a track's seed comes from. The music follows the player's rig, not
/// each server, so a run keeps one sound until the rig changes
/// (decisions.md, "Sound and music").
public enum MusicSeed {
    /// The seed of a rig: its parts' slots and names, in order.
    public static func rig(_ parts: [BreachRigPart]) -> UInt64 {
        Seed.derive(0, "music/rig/" + parts.map { "\($0.slot) \($0.name)" }.joined(separator: "/"))
    }
}
