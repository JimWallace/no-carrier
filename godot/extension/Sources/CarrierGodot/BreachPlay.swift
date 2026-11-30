import CarrierCore

/// A breach as the Godot screens play it: the engine and state, the log,
/// and the last action's events for the animation.
struct BreachPlay {
    let engine: BreachEngine
    private(set) var state: BreachState
    private(set) var log: [String] = []
    private(set) var lastEvents: [BreachEvent] = []
    /// Region breach: the hand card picked up, waiting for a region.
    private(set) var selectedCard: Int?

    var content: BreachContent { engine.content }

    init(
        content: BreachContent, seed: UInt64, roleID: String, deck: [String]? = nil, owned: Int? = nil,
        regions: Bool = false, rig: (BreachServer) -> BreachServerRig? = { _ in nil }
    ) {
        engine = BreachEngine(content: content)
        let (state, events) = engine.start(
            seed: seed, roleID: roleID, deck: deck, owned: owned, regions: regions, rig: rig)
        self.state = state
        log = events.map(\.line).filter { !$0.isEmpty }
    }

    mutating func send(_ action: BreachAction) {
        let (next, events) = engine.apply(action, to: state)
        state = next
        lastEvents = events
        log += events.map(\.line).filter { !$0.isEmpty }
    }

    /// A click on hand card `index`: runs it; in a region breach, picks it
    /// up (or puts it down) to be dropped on a region.
    mutating func clickCard(_ index: Int) {
        guard state.board != nil else {
            send(.play(handIndex: index))
            return
        }
        selectedCard = selectedCard == index ? nil : index
    }

    /// A click on region `index` in a region breach: runs the card picked
    /// up there.
    mutating func clickRegion(_ index: Int) {
        guard let card = selectedCard else { return }
        selectedCard = nil
        send(.playInto(handIndex: card, region: index))
    }
}
