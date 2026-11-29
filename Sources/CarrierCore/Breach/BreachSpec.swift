/// One line of a rig panel: `CPU  M486DX2/66  3 ENERGY`. A nil value is a
/// spec the player has not learned yet (`??`); the effect says what the
/// spec does to this breach.
public struct BreachSpec: Sendable, Equatable {
    public let label: String
    public let value: String?
    public let effect: String

    public init(label: String, value: String?, effect: String = "") {
        self.label = label
        self.value = value
        self.effect = effect
    }

    /// The line as the terminal and the log print it.
    public var text: String { label + " " + (value ?? "??") + (effect.isEmpty ? "" : ": " + effect) }
}
