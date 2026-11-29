import CarrierCore
import SwiftGodot

/// The activity round a breach: the player's terminal scrolling code, the
/// server's log, and the wire between them. The screen is rebuilt on every
/// action, so the feed lives in `NoCarrierGame` and binds to each new
/// screen's labels (`AmbientView`).
///
/// It draws only from its own PRNG, seeded from the breach's seed, and moves
/// with the frame's delta: under Movie Maker's fixed frame rate, the same
/// seed and inputs record the same frames. It quickens as the alarm climbs
/// (`heat`), and events put their own lines in (`react`).
final class AmbientFeed {
    typealias Line = AmbientText.Line

    static let laneWidth = 56
    static let sparkWidth = 32
    static let hexWidth = 26
    private static let keep = 48

    private var rng: Xoshiro256StarStar
    private var context: AmbientText.Context
    private var tty: [Line] = []
    private var syslog: [Line] = []
    private var pendingTTY: [Line] = []
    private var pendingSyslog: [Line] = []
    /// Lines from an event wait this long, so they land with its animation.
    private var hold = 0.0
    private var ttyClock = 0.0
    private var syslogClock = 0.0
    private var netClock = 0.0
    private var sparkClock = 0.0
    /// The server's fake clock, in seconds.
    private var seconds: Int
    /// The alarm as a fraction of its maximum: the fuller, the busier.
    var heat = 0.0
    private var outbound: [Bool]
    private var inbound: [Bool]
    private var burstOut = 0
    private var burstIn = 0
    private var recent = 0
    private var spark: [Int]
    private var bytes: [UInt8]
    private var sent = 0
    private var received = 0
    private var view: AmbientView.Refs?
    /// The played programs' traffic still to come (`NetScript`), and the
    /// frame on the wire now.
    private var script: [NetScript.Frame] = []
    private var frame: NetScript.Frame?

    init(play: BreachPlay) {
        var rng = Xoshiro256StarStar(seed: Seed.derive(play.state.seed, "ambient"))
        context = AmbientText.Context(rng: &rng, play: play)
        seconds = rng.nextInt(in: 3600...4 * 3600)
        outbound = Array(repeating: false, count: Self.laneWidth)
        inbound = Array(repeating: false, count: Self.laneWidth)
        spark = (0..<Self.sparkWidth).map { _ in rng.nextInt(in: 0...2) }
        bytes = (0..<Self.hexWidth).map { _ in UInt8(rng.nextInt(below: 256)) }
        self.rng = rng
        for _ in 0..<Self.keep / 2 {
            tty.append(AmbientText.tty(&self.rng, context))
            syslog.append(nextSyslogLine())
        }
    }

    /// Shows the feed on a newly drawn screen.
    func bind(_ refs: AmbientView.Refs?, alarm: Int, max: Int) {
        view = refs
        heat = max > 0 ? Double(Swift.min(alarm, max)) / Double(max) : 0
        renderLines(tty, into: refs?.tty ?? [])
        renderLines(syslog, into: refs?.syslog ?? [])
        renderNet()
    }

    /// The lines and traffic for these events, after `delay` seconds.
    func react(_ events: [BreachEvent], play: BreachPlay, after delay: Double) {
        context.learn(play)
        hold = delay
        for event in events {
            for said in AmbientText.lines(for: event, &rng, context) {
                switch said.channel {
                case .tty: pendingTTY.append(said.line)
                case .syslog: pendingSyslog.append(said.line)
                }
            }
            if let program = Self.script(for: event, play: play, rng: &rng, context: context) {
                script += program.frames
                continue
            }
            switch event {
            case .ran(_, let gained, _): burstOut += 12 + 6 * gained.count
            case .chipped(_, let amount, _): burstOut += 4 + amount
            case .fizzled: burstIn += 6
            case .sysopActs: burstIn += 18
            case .passwordCracked: burstIn += 8
            default: break
            }
        }
    }

    /// Whether a program's traffic is still on the wire or waiting to go.
    var isPlaying: Bool { !script.isEmpty || frame != nil }

    /// The traffic of the program an event ran, if its card names a
    /// pattern.
    private static func script(
        for event: BreachEvent, play: BreachPlay, rng: inout Xoshiro256StarStar, context: AmbientText.Context
    ) -> NetScript? {
        let name: String
        let failed: Bool
        switch event {
        case .ran(let card, _, _), .daemonFired(let card, _):
            (name, failed) = (card, false)
        case .fizzled(let card, _, _):
            (name, failed) = (card, true)
        default:
            return nil
        }
        guard let card = play.content.cards.first(where: { $0.name == name }) else { return nil }
        return NetScript(card, failed: failed, rng: &rng, context: context, content: play.content)
    }

    /// A scrap of code for a card's burst, from the feed's own PRNG.
    func token() -> String {
        AmbientText.token(&rng)
    }

    /// Moves everything on by `delta` seconds.
    func tick(_ delta: Double) {
        guard let view else { return }
        hold = Swift.max(0, hold - delta)
        let pace = 1 - 0.7 * heat
        ttyClock += delta
        let ttyBeat = pendingTTY.isEmpty || hold > 0 ? 0.32 * pace : 0.06
        if ttyClock >= ttyBeat {
            ttyClock = 0
            let line = hold == 0 && !pendingTTY.isEmpty ? pendingTTY.removeFirst() : AmbientText.tty(&rng, context)
            push(line, to: &tty)
            renderLines(tty, into: view.tty)
        }
        syslogClock += delta
        let syslogBeat = pendingSyslog.isEmpty || hold > 0 ? 0.75 * pace : 0.09
        if syslogClock >= syslogBeat {
            syslogClock = 0
            let line: Line
            if hold == 0 && !pendingSyslog.isEmpty {
                seconds += 1
                let next = pendingSyslog.removeFirst()
                line = Line(text: AmbientText.clock(seconds) + " " + next.text, tone: next.tone)
            } else {
                line = nextSyslogLine()
            }
            push(line, to: &syslog)
            renderLines(syslog, into: view.syslog)
        }
        netClock += delta
        if netClock >= 0.05 {
            netClock = 0
            stepNet()
        }
        sparkClock += delta
        if sparkClock >= 0.2 {
            sparkClock = 0
            spark.removeFirst()
            spark.append(Swift.min(7, recent / 2 + rng.nextInt(in: 0...1 + Int(heat * 3))))
            recent = 0
        }
        renderNet()
    }

    private func nextSyslogLine() -> Line {
        seconds += rng.nextInt(in: 1...7)
        return AmbientText.syslog(&rng, context, clock: AmbientText.clock(seconds), heat: heat)
    }

    private func push(_ line: Line, to lines: inout [Line]) {
        lines.append(line)
        if lines.count > Self.keep { lines.removeFirst(lines.count - Self.keep) }
    }

    /// Packets move one cell along each lane: out to the server on the
    /// top lane, back on the bottom one.
    private func stepNet() {
        frame = hold == 0 && !script.isEmpty ? script.removeFirst() : nil
        let chance = 10 + Int(heat * 40)
        var out = burstOut > 0 || rng.nextInt(below: 100) < chance
        var back = burstIn > 0 || rng.nextInt(below: 100) < chance / 2
        if let frame {
            // A program's script owns the wire while it plays.
            out = frame.out
            back = frame.back
            if frame.cut {
                outbound = outbound.map { _ in false }
                inbound = inbound.map { _ in false }
            }
        }
        if burstOut > 0 { burstOut -= 1 }
        if burstIn > 0 { burstIn -= 1 }
        outbound.removeLast()
        outbound.insert(out, at: 0)
        inbound.removeFirst()
        inbound.append(back)
        if out {
            recent += 1
            sent += rng.nextInt(in: 40...1500)
        }
        if back {
            recent += 1
            received += rng.nextInt(in: 40...576)
        }
        bytes.removeFirst()
        bytes.append(UInt8(rng.nextInt(below: 256)))
    }

    private func renderLines(_ lines: [Line], into labels: [Label]) {
        let shown = Array(lines.suffix(labels.count))
        let blank = labels.count - shown.count
        for (index, label) in labels.enumerated() {
            guard index >= blank else {
                label.text = ""
                continue
            }
            let line = shown[index - blank]
            label.text = line.text
            label.addThemeColorOverride(name: "font_color", color: AmbientView.color(line.tone))
        }
    }

    private func renderNet() {
        guard let view else { return }
        let wire = String(outbound.map { $0 ? ">" : "-" })
        let back = String(inbound.map { $0 ? "<" : "-" })
        let target = frame?.target
        show(
            view.outbound, "TX  TTY0 [" + wire + "] " + (target?.text ?? context.address), target?.tone, Phosphor.green)
        let inbound = frame?.inbound
        show(
            view.inbound, inbound?.text ?? "RX  TTY0 [" + back + "] " + context.host, inbound?.tone,
            AmbientView.color(.normal))
        let blocks: [Character] = [
            "_", "\u{2581}", "\u{2582}", "\u{2583}", "\u{2584}", "\u{2585}", "\u{2586}", "\u{2587}",
        ]
        let graph = String(spark.map { blocks[Swift.max(0, Swift.min(7, $0))] })
        let rate = spark.suffix(5).reduce(0, +) * 37 + 12
        view.spark.text = "LOAD " + graph + "  \(rate / 10).\(rate % 10) KB/S"
        view.stats.text =
            "OUT \(String(sent / 1024).leftPadded(to: 6, with: "0"))K  IN \(String(received / 1024).leftPadded(to: 6, with: "0"))K"
        let hex = frame?.hex
        show(view.hex, hex?.text ?? bytes.map { AmbientText.hex($0) }.joined(separator: " "), hex?.tone, Phosphor.dim)
        let ports = frame?.ports
        let known = "PORTS  " + context.services.map { "\($0.port)/\($0.daemon)" }.joined(separator: "  ")
        show(view.ports, ports?.text ?? known, ports?.tone, Phosphor.green)
    }

    /// Sets a wire line, in `tone` while a script holds it and in its own
    /// color otherwise.
    private func show(_ label: Label, _ text: String, _ tone: AmbientText.Tone?, _ normal: Color) {
        label.text = text
        label.addThemeColorOverride(name: "font_color", color: tone.map(AmbientView.color) ?? normal)
    }
}
