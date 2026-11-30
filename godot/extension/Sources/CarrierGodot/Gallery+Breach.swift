import CarrierCore
import SwiftGodot

/// The breach's sheets: start Godot with `-- --mode breach --gallery NAME`.
extension Gallery {
    static let breachSheets = ["net", "breach-cards", "region-starter", "region-pool"]

    static func makeBreach(_ name: String, play: BreachPlay) -> Control {
        switch name {
        case "net":
            return sheet("NET: EACH CARD PATTERN, PLAYED ON A LOOP", netPatterns(play))
        case "breach-cards":
            return sheet(
                "BREACH CARD: EVERY PROGRAM, AS DEALT ON THE FIRST TURN",
                play.content.cards.map { card in (card.id, BreachCardView.make(BreachView.model(play, card: card)) {}) }
            )
        case "region-starter":
            return sheet("REGION BREACH: THE STARTER DECK", regionCards(play.content.regions?.starterDeck ?? [], play))
        case "region-pool":
            return sheet("REGION BREACH: THE REWARD POOL", regionCards(play.content.regions?.pool ?? [], play))
        default:
            return Phosphor.label(
                "NO BREACH GALLERY \(name.uppercased()). TRY: " + breachSheets.joined(separator: ", ").uppercased(),
                color: Phosphor.red)
        }
    }

    /// The region breach's cards by id, as dealt.
    private static func regionCards(_ ids: [String], _ play: BreachPlay) -> [(String, Control)] {
        ids.compactMap { play.content.card($0) }.map { card in
            (card.id, BreachCardView.make(BreachView.model(play, card: card)) {})
        }
    }

    /// One live NET panel for each pattern, with the first card that names
    /// it, and one more for a card that fails. Each panel has its own feed
    /// and replays its card when the script ends.
    private static func netPatterns(_ play: BreachPlay) -> [(String, Control)] {
        var samples: [(BreachCard, Bool)] = BreachNetPattern.allCases.compactMap { pattern in
            play.content.cards.first { $0.net == pattern }.map { ($0, false) }
        }
        if let first = samples.first?.0 { samples.append((first, true)) }
        return samples.map { card, failed in
            let caption = (card.net?.rawValue ?? "-") + ": " + card.name + (failed ? ", failed" : "")
            return (caption, livePanel(card, failed: failed, play: play))
        }
    }

    private static func livePanel(_ card: BreachCard, failed: Bool, play: BreachPlay) -> Control {
        var labels: [Label] = []
        let panel = AmbientView.wire(&labels)
        panel.customMinimumSize = Vector2(x: 680, y: 0)
        let feed = AmbientFeed(play: play)
        feed.bind(AmbientView.refs(tty: [], syslog: [], wire: labels), alarm: 0, max: play.content.alarm.max)
        let event: BreachEvent =
            failed
            ? .fizzled(card: card.name, because: "REFUSED", alarm: 0) : .ran(card: card.name, gained: [], alarm: 0)
        let timer = Timer()
        timer.waitTime = 0.05
        timer.autostart = true
        timer.timeout.connect {
            if !feed.isPlaying { feed.react([event], play: play, after: 0.4) }
            feed.tick(0.05)
        }
        panel.addChild(node: timer)
        return panel
    }
}
