package import CarrierCore

/// One breach as the terminal plays it: the engine, the state and the log.
package struct BreachSession {
    package let engine: BreachEngine
    package private(set) var state: BreachState
    package private(set) var log: [String] = []

    package init(
        engine: BreachEngine, seed: UInt64, roleID: String, owned: Int? = nil,
        rig: (BreachServer) -> BreachServerRig? = { _ in nil }
    ) {
        self.engine = engine
        let (state, events) = engine.start(seed: seed, roleID: roleID, owned: owned, rig: rig)
        self.state = state
        append(events)
    }

    /// A line the player typed: `2` runs hand card 2, `D 2` drops it, `E`
    /// ends the turn, `J` jacks out.
    @discardableResult
    package mutating func submit(_ text: String) -> Bool {
        let words = text.uppercased().split(separator: " ").map(String.init)
        guard let first = words.first else { return true }
        note(">" + text.uppercased())
        let action: BreachAction?
        switch (first, words.count) {
        case ("E", 1), ("END", 1): action = .endTurn
        case ("J", 1), ("JACK", 1), ("JACKOUT", 1): action = .jackOut
        case ("D", 2), ("DROP", 2): action = Int(words[1]).map { .drop(handIndex: $0 - 1) }
        case ("QUIT", 1): return false
        case ("HELP", 1), ("?", 1):
            note("N: RUN HAND CARD N. D N: DROP IT (\(engine.content.dropCost) EN).")
            note("E: END TURN. J: JACK OUT WITH THE PRIZE SHOWN.")
            note("REACH ROOT TO OWN IT. A TRACE LOSES ALL BUT BANKED PRIZES.")
            return true
        default: action = words.count == 1 ? Int(first).map { .play(handIndex: $0 - 1) } : nil
        }
        guard let action else {
            note("?SYNTAX ERROR. TYPE HELP.")
            return true
        }
        let (next, events) = engine.apply(action, to: state)
        state = next
        append(events)
        return true
    }

    package mutating func note(_ line: String) {
        log += Columns.wrap(line, indent: " ")
    }

    private mutating func append(_ events: [BreachEvent]) {
        for event in events { note(event.line) }
    }
}
