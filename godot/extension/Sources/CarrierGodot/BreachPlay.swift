import CarrierCore

/// A breach as the Godot screens play it: the engine and state, the log,
/// the last action's events for the animation, and whether the next card
/// click drops instead of runs (the UI's, never the engine's).
struct BreachPlay {
    let engine: BreachEngine
    private(set) var state: BreachState
    private(set) var log: [String] = []
    private(set) var lastEvents: [BreachEvent] = []
    var dropping = false

    var content: BreachContent { engine.content }

    init(
        content: BreachContent, seed: UInt64, roleID: String, owned: Int? = nil,
        rig: (BreachServer) -> BreachServerRig? = { _ in nil }
    ) {
        engine = BreachEngine(content: content)
        let (state, events) = engine.start(seed: seed, roleID: roleID, owned: owned, rig: rig)
        self.state = state
        log = events.map(\.line)
    }

    mutating func send(_ action: BreachAction) {
        let (next, events) = engine.apply(action, to: state)
        state = next
        lastEvents = events
        log += events.map(\.line)
        dropping = false
    }

    /// A click on hand card `index`: runs it, or drops it in drop mode.
    mutating func clickCard(_ index: Int) {
        send(dropping ? .drop(handIndex: index) : .play(handIndex: index))
    }
}
