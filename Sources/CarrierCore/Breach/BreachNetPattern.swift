/// How a program looks on the wire: the shape of the traffic a frontend
/// draws when it runs (the Godot NET panel). Flavour only: no rule reads
/// it, so changing a card's pattern changes no outcome.
public enum BreachNetPattern: String, Codable, Sendable, Equatable, CaseIterable {
    /// Single probes go out evenly and the open ports come back one by one.
    case scan
    /// The wire packed solid with guesses, and rejects coming back.
    case flood
    /// One packet out, one back, then a steady session on one port.
    case handshake
    /// Little out, a big wave back.
    case download
    /// A NOP sled and a return address go down the wire.
    case inject
    /// A slow trickle back: what was captured.
    case sniff
    /// One packet out, then the wire goes still.
    case quiet
    /// The traffic leaves through an owned host.
    case pivot
}
