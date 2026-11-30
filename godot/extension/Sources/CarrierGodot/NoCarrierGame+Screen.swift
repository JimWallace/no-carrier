import CarrierCore
import SwiftGodot

/// Swapping what is on screen: the dial-in and hang-up transitions round
/// a contract's fight, an error message, and the page under the margin.
extension NoCarrierGame {
    /// Desk to battle: the zoom, the modem, the CRT warming up.
    func dialIn(node: Int, session: ContractSession, screen: Control) {
        animating = true
        let machine = session.state.network.nodes[node].machine
        let lines = [
            "ATDT 555-0\(100 + node)", "CARRIER \(machine.modem.name)", "CONNECT \(machine.hostname)",
        ]
        DialTransition.dialIn(
            on: self, screen: screen, toward: DeskMapView.screenPoint(of: node, in: session.state.network),
            lines: lines,
            swap: { [weak self] in
                self?.redraw()
                return self?.screen
            },
            done: { [weak self] in self?.animating = false })
    }

    /// Battle to desk: NO CARRIER, the monitor switching off, the desk.
    func hangUp(screen: Control) {
        animating = true
        DialTransition.hangUp(
            on: self, screen: screen,
            swap: { [weak self] in
                self?.redraw()
                return self?.screen
            },
            done: { [weak self] in self?.animating = false })
    }

    func show(message: String) {
        let label = Phosphor.label(message, color: Phosphor.red, size: 20)
        label.autowrapMode = .wordSmart
        replace(with: label)
    }

    func replace(with page: Control, margin inset: Int32 = 16) {
        if let screen {
            removeChild(node: screen)
            screen.queueFree()
        }
        let margin = MarginContainer()
        margin.setAnchorsAndOffsetsPreset(.fullRect)
        for side in ["left", "right", "top", "bottom"] {
            margin.addThemeConstantOverride(name: StringName("margin_\(side)"), constant: inset)
        }
        let background = ColorRect()
        background.color = Phosphor.background
        background.setAnchorsAndOffsetsPreset(.fullRect)
        background.mouseFilter = .ignore
        let holder = Control()
        holder.setAnchorsAndOffsetsPreset(.fullRect)
        holder.addChild(node: background)
        margin.addChild(node: page)
        holder.addChild(node: margin)
        addChild(node: holder)
        screen = holder
        screenPage = margin
    }
}
