extension ObjectiveDefinition {
    /// What the contract asks for and how it starts, in the player's words:
    /// one short line each, derived from the definition so a content change
    /// moves the briefing with it. The Godot menu shows it under each
    /// objective.
    public var briefing: [String] {
        var lines: [String] = []
        switch win {
        case .captureRoot: lines.append("WIN: CAPTURE THE ROOT NODE.")
        case .exfiltrate: lines.append("WIN: COPY THE TARGET FILE, THEN JACK OUT.")
        }
        switch fog {
        case .off: lines.append("THE WHOLE NETWORK IS MAPPED.")
        case .partial: lines.append("EVERY NODE DETECTED. SCAN TO SEE INSIDE.")
        case .on: lines.append("THE NETWORK IS DARK. SCAN TO SEE IT.")
        }
        lines.append(startAlert > 0 ? "THE SYSOP IS AWAKE: ALERT \(startAlert)." : "THE SYSOP IS ASLEEP. STAY QUIET.")
        if ghost { lines.append("A BREACHED NODE CAN BE GHOSTED.") }
        return lines
    }
}
