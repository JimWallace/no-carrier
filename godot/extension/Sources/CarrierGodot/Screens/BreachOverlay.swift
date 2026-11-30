import CarrierCore
import SwiftGodot

/// The end of a breach: how it ended, what was kept, and the run's next
/// step: a program to pick for the next server, or a new run.
enum BreachOverlay {
    /// `next` names the next server's role, or is nil when the run is over.
    /// `pick` adds a program (nil: skip) and goes on; `again` starts a new run.
    static func ended(
        _ play: BreachPlay, next: String?, pick: @escaping (String?) -> Void, again: @escaping () -> Void
    ) -> Control {
        let box = Phosphor.vbox(separation: 12)
        let prize = play.engine.prize(of: play.state)
        let (title, color): (String, Color) =
            switch play.state.outcome {
            case .rooted: ("ROOT ACCESS", Phosphor.amber)
            case .jackedOut: ("JACKED OUT", Phosphor.bright)
            case .timeUp: ("TIME UP", Phosphor.red)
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
        guard let next else {
            box.addChild(node: Phosphor.label("RUN OVER", color: Phosphor.dim, size: 18))
            box.addChild(node: Phosphor.button("NEW RUN", action: again))
            return box
        }
        box.addChild(node: Phosphor.label("ADD A PROGRAM. NEXT: \(next)", color: Phosphor.bright, size: 20))
        box.addChild(node: offer(play, pick: pick))
        box.addChild(node: Phosphor.button("SKIP") { pick(nil) })
        return box
    }

    /// The programs offered after this breach, each a card to click.
    private static func offer(_ play: BreachPlay, pick: @escaping (String?) -> Void) -> Control {
        let row = Phosphor.hbox(separation: 16)
        let regions = play.state.board != nil
        for id in play.engine.rewardOffer(seed: play.state.seed, regions: regions) {
            guard let card = play.content.card(id) else { continue }
            let rules = regions ? play.engine.regionRules(card) : play.engine.rules(card)
            let model = BreachCardView.Model(card: card, rules: rules, refusal: nil)
            row.addChild(node: BreachCardView.make(model) { pick(id) })
        }
        return row
    }
}
