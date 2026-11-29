import CarrierCore

/// What the feeds say about each breach event: the program just run on the
/// player's terminal, the server's side of it in its log, and the sysop in
/// red when it acts. Read from the events, as everything a frontend shows.
extension AmbientText {
    typealias Said = (channel: Channel, line: Line)

    static func lines(for event: BreachEvent, _ rng: inout Xoshiro256StarStar, _ context: Context) -> [Said] {
        switch event {
        case .turnStarted(let turn, _):
            return [(.tty, Line(text: "-- TURN \(turn) --", tone: .normal))]
        case .ran(let card, let gained, _):
            return ran(card, gained: gained, &rng, context)
        case .fizzled(let card, let because, _):
            return [
                (.tty, Line(text: "$ ./" + slug(card), tone: .normal)),
                (.tty, Line(text: "  ERR: " + because, tone: .red)),
                (.syslog, Line(text: daemon(&rng, context) + ": REFUSED " + slug(card), tone: .amber)),
            ]
        case .revealed(let found):
            return found.map { (.tty, Line(text: "  FOUND: " + $0, tone: .amber)) }
        case .chipped(let by, let amount, let left):
            let round = (0..<4).map { _ in hex(UInt8(rng.nextInt(below: 256))) }.joined()
            return [
                (.tty, Line(text: "  \(slug(by)) ROUND \(round): -\(amount)", tone: .amber)),
                (.tty, Line(text: "  KEYSPACE LEFT " + (left.map(String.init) ?? "??"), tone: .dim)),
            ]
        case .passwordCracked:
            return [
                (.tty, Line(text: "  ** MATCH: ROOT/******** **", tone: .bright)),
                (.syslog, Line(text: "LOGIN: ROOT ON TTYP\(rng.nextInt(below: 4)) FROM \(context.home)", tone: .amber)),
            ]
        case .reachedDepth(let depth, let prize):
            return [(.tty, Line(text: "  DEPTH \(depth): \(prize) IN REACH", tone: .bright))]
        case .installed(let card):
            return [(.tty, Line(text: "  \(slug(card)) RESIDENT, PID \(rng.nextInt(in: 200...999))", tone: .normal))]
        case .daemonFired(let card, let gained):
            let what = gained.isEmpty ? "UNLOADED" : gained.joined(separator: ", ")
            return [(.tty, Line(text: "  [\(slug(card))] " + what, tone: gained.isEmpty ? .dim : .bright))]
        case .primed(let card):
            return [(.tty, Line(text: "  \(slug(card)): RET ADDR SET, ARMED", tone: .bright))]
        case .pivoted:
            return [(.tty, Line(text: "  ROUTE VIA OWNED HOST: NOISE HALVED", tone: .normal))]
        case .handDiscarded(let count):
            return [(.tty, Line(text: "$ FLUSH \(count)", tone: .dim))]
        case .sysopPlans(let plan, _):
            return [(.syslog, Line(text: "ROOT: " + plan, tone: .amber))]
        case .sysopActs(let plan, let removed, _):
            return sysop(plan, removed: removed, &rng, context)
        case .ended(.rooted, _):
            return [(.tty, Line(text: "# ID", tone: .bright)), (.tty, Line(text: "UID=0(ROOT) GID=0", tone: .bright))]
        case .ended(.traced, _):
            return [(.tty, Line(text: "NO CARRIER", tone: .red)), (.syslog, Line(text: "TRACE COMPLETE", tone: .red))]
        case .ended(.jackedOut, _):
            return [(.tty, Line(text: "+++ATH0", tone: .normal)), (.tty, Line(text: "OK", tone: .normal))]
        case .rejected(let reason):
            return [(.tty, Line(text: "?" + reason.label, tone: .red))]
        default:
            return []
        }
    }

    private static func ran(
        _ card: String, gained: [String], _ rng: inout Xoshiro256StarStar, _ context: Context
    )
        -> [Said]
    {
        var said: [Said] = [
            (.tty, Line(text: "$ ./\(slug(card)) \(context.address)", tone: .normal)),
            (.tty, Line(text: "  CONNECT \(context.address):\(port(&rng, context)) OK", tone: .dim)),
            (.syslog, Line(text: daemon(&rng, context) + ": CONNECT FROM \(context.home)", tone: .normal)),
        ]
        for access in gained {
            said.append((.tty, Line(text: "  + \(access) GRANTED", tone: .bright)))
        }
        return said
    }

    private static func sysop(
        _ plan: String, removed: [String], _ rng: inout Xoshiro256StarStar, _ context: Context
    )
        -> [Said]
    {
        let commands = ["NETSTAT -A", "WHO", "PS -EF | GREP TTYP", "KILL -9 \(rng.nextInt(in: 200...999))", "LAST -10"]
        var said: [Said] = [
            (.syslog, Line(text: "ROOT@\(context.host)# " + (rng.pick(commands) ?? "WHO"), tone: .red)),
            (.syslog, Line(text: "SYSOP " + plan, tone: .red)),
        ]
        if !removed.isEmpty {
            said.append((.syslog, Line(text: "REVOKED: " + removed.joined(separator: ", "), tone: .red)))
            said.append((.tty, Line(text: "*** CONNECTION RESET BY PEER ***", tone: .red)))
        }
        return said
    }

    private static func daemon(_ rng: inout Xoshiro256StarStar, _ context: Context) -> String {
        (rng.pick(context.services)?.daemon ?? "INETD") + "[\(rng.nextInt(in: 100...999))]"
    }

    /// A card's name as a program on disk: `BRUTE FORCE` is `BRUTE_FORCE`.
    static func slug(_ name: String) -> String {
        name.replacing(" ", with: "_")
    }
}
