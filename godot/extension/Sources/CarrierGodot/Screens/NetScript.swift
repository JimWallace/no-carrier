import CarrierCore

/// One program's traffic on the NET panel, from the pattern its card names
/// (`BreachCard.net`): a list of frames, one for each step of the wire
/// (`AmbientFeed` steps every 0.05 s). A frame says whether a packet goes
/// out and whether one comes back, and can take over a line of the panel:
/// the target, the hex row, the ports. Louder cards make longer, busier
/// scripts, so the wire says how much noise a program made. A program that
/// failed is cut short by a reset.
///
/// It draws only from the feed's PRNG, so a recording stays repeatable.
struct NetScript {
    typealias Line = AmbientText.Line

    struct Frame {
        var out = false
        var back = false
        /// The TX line's target, instead of the server's address.
        var target: Line?
        /// The RX line, instead of the packets coming back.
        var inbound: Line?
        var hex: Line?
        var ports: Line?
        /// Clears both lanes: the connection is cut.
        var cut = false
    }

    private(set) var frames: [Frame] = []

    /// The script for `card`, or nil when it names no pattern.
    init?(
        _ card: BreachCard, failed: Bool, rng: inout Xoshiro256StarStar, context: AmbientText.Context,
        content: BreachContent
    ) {
        guard let pattern = card.net else { return nil }
        let loud = max(card.loud, 0)
        switch pattern {
        case .scan: scan(loud, context)
        case .flood: flood(loud, &rng)
        case .handshake: handshake(card, loud, context, content)
        case .download: download(loud)
        case .inject: inject(loud, &rng)
        case .sniff: sniff(&rng)
        case .quiet: quiet()
        case .pivot: pivot(loud, &rng)
        }
        if failed { reset() }
    }

    // MARK: - The patterns

    /// Probes go out one by one down the common ports; the open ones answer
    /// and are added to the ports line as they are found.
    private mutating func scan(_ loud: Int, _ context: AmbientText.Context) {
        let open = context.services.map(\.port)
        // Sorted: a Set's own order changes from run to run, and a recording
        // of the same seed must not.
        let probes = Set(Self.commonPorts.prefix(8 + 2 * loud) + open).sorted()
        var found: [String] = []
        for port in probes {
            for step in 0..<4 {
                var frame = Frame(out: step == 0)
                if step == 2, let service = context.services.first(where: { $0.port == port }) {
                    frame.back = true
                    found.append("\(service.port)/\(service.daemon)")
                }
                let line = (["PORTS "] + found + ["?:\(port)"]).joined(separator: "  ")
                frame.ports = Line(text: line, tone: .bright)
                frames.append(frame)
            }
        }
        let done = (["PORTS "] + found + [found.isEmpty ? "NONE OPEN" : "DONE"]).joined(separator: "  ")
        frames += Array(repeating: Frame(ports: Line(text: done, tone: .bright)), count: 12)
    }

    /// The wire packed solid with login guesses; every third comes back
    /// refused.
    private mutating func flood(_ loud: Int, _ rng: inout Xoshiro256StarStar) {
        var guess = rng.pick(Self.guesses) ?? "ROOT/ROOT"
        for step in 0..<(24 + 8 * loud) {
            if step.isMultiple(of: 3) { guess = rng.pick(Self.guesses) ?? guess }
            frames.append(Frame(out: true, back: step % 3 == 2, hex: Line(text: "TRY " + guess, tone: .amber)))
        }
    }

    /// SYN, SYN ACK, ACK, then a steady session on the card's port, lit on
    /// the ports line.
    private mutating func handshake(
        _ card: BreachCard, _ loud: Int, _ context: AmbientText.Context, _ content: BreachContent
    ) {
        let tag = (card.neededTags + card.oneOfTags).first { $0.hasPrefix("svc:") }
        let service = tag.map { AmbientText.Context.service(for: $0, label: content.label(tag: $0)) }
        let port = service?.port ?? 23
        var shown = context.services
        if let service, !shown.contains(where: { $0.port == port }) { shown.append(service) }
        let ports = Line(
            text: (["PORTS "] + shown.map { $0.port == port ? "[\($0.port)/\($0.daemon)]" : "\($0.port)/\($0.daemon)" })
                .joined(separator: "  "),
            tone: .bright)
        let opening = [
            ("SYN  -> :\(port)", true, false), ("<- SYN ACK", false, true), ("ACK  -> :\(port)", true, false),
        ]
        for (text, out, back) in opening {
            for step in 0..<3 {
                frames.append(
                    Frame(
                        out: out && step == 0, back: back && step == 0, hex: Line(text: text, tone: .normal),
                        ports: ports))
            }
        }
        let session = Line(text: "SESSION :\(port) " + (service?.daemon ?? "OPEN"), tone: .bright)
        for step in 0..<(24 + 4 * loud) {
            frames.append(Frame(out: step.isMultiple(of: 3), back: step % 4 == 1, hex: session, ports: ports))
        }
    }

    /// Two requests out, then a long wave back as the table comes down.
    private mutating func download(_ loud: Int) {
        frames.append(Frame(out: true))
        frames.append(Frame())
        frames.append(Frame(out: true))
        let length = 32 + 6 * loud
        for step in 0..<length {
            let percent = (step + 1) * 100 / length
            frames.append(Frame(back: true, hex: Line(text: "FETCH TABLE  \(percent)%", tone: .amber)))
        }
    }

    /// A NOP sled goes down the wire byte by byte, then the return address
    /// lands, bright.
    private mutating func inject(_ loud: Int, _ rng: inout Xoshiro256StarStar) {
        let sled = 12 + 2 * loud
        for length in 1...sled {
            let text = Array(repeating: "90", count: length).joined(separator: " ")
            frames.append(Frame(out: true, hex: Line(text: text, tone: .normal)))
        }
        let address = [
            "BF", "FF", AmbientText.hex(UInt8(rng.nextInt(in: 0xC0...0xFE))),
            AmbientText.hex(UInt8(rng.nextInt(below: 256))),
        ]
        let landed = Line(text: "90 90 90 90  RET " + address.joined(separator: " "), tone: .bright)
        frames.append(Frame(out: true, back: true, hex: landed))
        frames += Array(repeating: Frame(hex: landed), count: 14)
    }

    /// A slow trickle back: the captured keystrokes, one at a time.
    private mutating func sniff(_ rng: inout Xoshiro256StarStar) {
        let typed = Array(rng.pick(Self.keystrokes) ?? "SU -")
        for count in 0...typed.count {
            let line = Line(text: "CAP  " + String(typed.prefix(count)), tone: .amber)
            for step in 0..<3 {
                frames.append(Frame(back: step == 0 && count > 0, hex: line))
            }
        }
        frames += Array(repeating: Frame(hex: Line(text: "CAP  " + String(typed) + " <CR>", tone: .amber)), count: 10)
    }

    /// One packet out, then nothing on the wire at all.
    private mutating func quiet() {
        frames.append(Frame(out: true))
        frames += Array(repeating: Frame(cut: true), count: 30)
    }

    /// The target moves to an owned host on the way in, and the traffic
    /// goes through it.
    private mutating func pivot(_ loud: Int, _ rng: inout Xoshiro256StarStar) {
        let relay = "10.\(rng.nextInt(in: 1...254)).\(rng.nextInt(in: 0...254)).\(rng.nextInt(in: 2...254))"
        let target = Line(text: "VIA " + relay, tone: .amber)
        for step in 0..<(30 + 4 * loud) {
            frames.append(Frame(out: step.isMultiple(of: 2), back: step % 5 == 3, target: target))
        }
    }

    /// The first part of the script, then a reset back and the lanes cut.
    private mutating func reset() {
        frames = Array(frames.prefix(max(6, frames.count / 3)))
        let rst = Line(text: "RX  TTY0 [<<<< RST  CONNECTION REFUSED", tone: .red)
        frames += Array(repeating: Frame(inbound: rst, cut: true), count: 14)
    }

    // MARK: - Words

    static let commonPorts = [21, 22, 23, 25, 53, 79, 80, 110, 139, 143, 443, 513]
    static let guesses = [
        "ROOT/ROOT", "ROOT/TOOR", "ADMIN/ADMIN", "ADMIN/1234", "GUEST/GUEST", "SYSOP/SYSOP", "ROOT/PASSWORD",
        "OPER/OPER", "FIELD/SERVICE", "ROOT/LETMEIN", "BACKUP/BACKUP", "UUCP/UUCP",
    ]
    static let keystrokes = ["SU -", "PASSWD", "TELNET GW", "MAIL -S PAYROLL", "LOGIN ADMIN", "VI .RHOSTS"]
}
