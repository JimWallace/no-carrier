import CarrierCore
import SwiftGodot

/// The end of a breach: how it ended, and what was kept.
enum BreachOverlay {
    static func ended(_ play: BreachPlay, again: @escaping () -> Void) -> Control {
        let box = Phosphor.vbox(separation: 12)
        let prize = play.engine.prize(of: play.state)
        let (title, color): (String, Color) =
            switch play.state.outcome {
            case .rooted: ("ROOT ACCESS", Phosphor.amber)
            case .jackedOut: ("JACKED OUT", Phosphor.bright)
            case .traced, nil: ("NO CARRIER", Phosphor.red)
            }
        box.addChild(node: Phosphor.label(title, color: color, size: 34))
        box.addChild(node: Phosphor.label("KEPT: " + (prize?.name ?? "NOTHING"), color: Phosphor.bright, size: 22))
        if let prize {
            box.addChild(node: Phosphor.label(prize.text, color: Phosphor.green))
        }
        for line in play.engine.aftermath(of: play.state) {
            box.addChild(
                node: Phosphor.label(line, color: line.hasPrefix("LOUD") ? Phosphor.red : Phosphor.amber, size: 18))
        }
        box.addChild(node: Phosphor.label("TURNS \(play.state.turn)  ALARM \(play.state.alarm)", color: Phosphor.dim))
        box.addChild(node: Phosphor.label("SEED \(Seed.display(play.state.seed))", color: Phosphor.dim))
        box.addChild(node: Phosphor.button("NEW BREACH", action: again))
        return box
    }
}
