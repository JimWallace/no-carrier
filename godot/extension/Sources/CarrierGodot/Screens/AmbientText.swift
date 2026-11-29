import CarrierCore

/// The words of the ambient feeds round a breach (`AmbientFeed`): code and
/// log lines that look busy and mean nothing, built only from the server's
/// known properties and the feed's own PRNG, so the same seed always shows
/// the same screen. None of it is a rule, and none of it gives a hidden
/// property away.
enum AmbientText {
    enum Tone {
        case dim, normal, bright, amber, red
    }

    enum Channel {
        case tty, syslog
    }

    struct Line {
        let text: String
        let tone: Tone
    }

    /// What the feeds talk about: names made up from the seed, and what the
    /// player knows of the server.
    struct Context {
        var host: String
        var address: String
        var home: String
        var os: String
        var hash: String?
        /// Known services as a daemon name and a port.
        var services: [(daemon: String, port: Int)]

        init(rng: inout Xoshiro256StarStar, play: BreachPlay) {
            let names = ["OSPREY", "KESTREL", "HALCYON", "MERIDIAN", "BRANDT", "VESPER", "CORMORANT", "LODESTAR"]
            host = (rng.pick(names) ?? "HOST") + "-" + String(rng.nextInt(in: 1...9)).leftPadded(to: 2, with: "0")
            address = "10.\(rng.nextInt(in: 1...254)).\(rng.nextInt(in: 0...254)).\(rng.nextInt(in: 2...254))"
            home = "172.16.\(rng.nextInt(in: 0...31)).\(rng.nextInt(in: 2...254))"
            os = ""
            services = []
            learn(play)
        }

        /// Takes in what the player now knows of the server.
        mutating func learn(_ play: BreachPlay) {
            let known = play.state.known
            os = play.content.os(play.state.server.osID)?.name ?? play.state.server.name
            hash = known.first { $0.hasPrefix("hash:") }.map { play.content.label(tag: $0) }
            services = known.filter { $0.hasPrefix("svc:") }.map {
                Self.service(for: $0, label: play.content.label(tag: $0))
            }
        }

        /// The daemon and port a service tag stands for.
        static func service(for tag: String, label: String) -> (daemon: String, port: Int) {
            switch tag {
            case "svc:ftp": ("FTPD", 21)
            case "svc:smb": ("SMBD", 139)
            case "svc:telnet": ("TELNETD", 23)
            case "svc:http": ("HTTPD", 80)
            default: (label + "D", 1024)
            }
        }
    }

    // MARK: - The player's terminal

    /// One line of the player's terminal: a hex dump, disassembly, a shell
    /// command or a line of code.
    static func tty(_ rng: inout Xoshiro256StarStar, _ context: Context) -> Line {
        switch rng.nextInt(below: 10) {
        case 0, 1, 2: return Line(text: hexDump(&rng, context), tone: .dim)
        case 3, 4, 5: return Line(text: disassembly(&rng), tone: .dim)
        case 6, 7:
            let commands = [
                "NC -V \(context.address) \(port(&rng, context))",
                "./SCAN -S \(context.address)",
                "CC -O2 SPLOIT.C -O SPLOIT",
                "STRINGS CORE | GREP -I PASS",
                "TAIL -F /TMP/.X/LOG",
                "XXD -L 64 DUMP.BIN",
                "PING -C 1 \(context.address)",
                "TRACEROUTE \(context.address)",
            ]
            return Line(text: "$ " + (rng.pick(commands) ?? ""), tone: .normal)
        default:
            let code = [
                "FOR (I = 0; I < N; I++) BUF[I] ^= KEY;",
                "IF (RECV(FD, BUF, 512, 0) < 0) GOTO OUT;",
                "MEMCPY(RET + 4, SHELL, SIZEOF SHELL);",
                "WHILE (!DONE) DONE = PROBE(SOCK, ++P);",
                "SIN.SIN_PORT = HTONS(\(port(&rng, context)));",
                "*(LONG *)(BUF + 268) = 0XBFFFF6A0;",
                "SETUID(0); EXECVE(ARGV[0], ARGV, 0);",
            ]
            return Line(text: "  " + (rng.pick(code) ?? ""), tone: .dim)
        }
    }

    private static func hexDump(_ rng: inout Xoshiro256StarStar, _ context: Context) -> String {
        let words = [context.os, context.host, "PASSWD", "LOGIN: ", "ROOT", "/ETC/", context.hash ?? "SHADOW", "GUEST"]
        let word = String((rng.pick(words) ?? "").prefix(8)).padding(8).replacing(" ", with: ".")
        let bytes = word.utf8.map { hex($0) }.joined(separator: " ")
        let offset = String(rng.nextInt(below: 0x10000), radix: 16, uppercase: true).leftPadded(to: 4, with: "0")
        return "\(offset)  \(bytes)  |\(word)|"
    }

    private static func disassembly(_ rng: inout Xoshiro256StarStar) -> String {
        let instructions = [
            ("55", "PUSH BP"), ("89E5", "MOV BP,SP"), ("31C0", "XOR AX,AX"), ("CD80", "INT 80H"),
            ("EBFE", "JMP $"), ("90", "NOP"), ("8B4508", "MOV AX,[BP+8]"), ("C3", "RET"),
            ("E8F4FF", "CALL 0FFF4"), ("3D0000", "CMP AX,0"), ("7405", "JZ +5"), ("50", "PUSH AX"),
        ]
        let (bytes, mnemonic) = rng.pick(instructions) ?? ("90", "NOP")
        let segment = String(rng.nextInt(below: 0x10000), radix: 16, uppercase: true).leftPadded(to: 4, with: "0")
        return "0040:\(segment)  \(bytes.padding(7)) \(mnemonic)"
    }

    // MARK: - The server's log

    /// One line of the server's log; nervier as `heat` (0 to 1) climbs.
    static func syslog(_ rng: inout Xoshiro256StarStar, _ context: Context, clock: String, heat: Double) -> Line {
        let prefix = "\(clock) "
        if heat > 0.5, rng.nextInt(below: 100) < Int(heat * 60) {
            let alerts = [
                "IDSD: SCAN FROM \(context.home)",
                "AUDIT: \(rng.nextInt(in: 2...9)) BAD LOGINS TTYP\(rng.nextInt(below: 4))",
                "KERNEL: ETH0 RX OVERRUN",
                "WATCHD: ANOMALY \(Int(heat * 100))",
            ]
            return Line(text: prefix + (rng.pick(alerts) ?? ""), tone: heat > 0.8 ? .red : .amber)
        }
        if let service = rng.pick(context.services), rng.nextInt(below: 3) > 0 {
            let pid = "[\(rng.nextInt(in: 100...999))]"
            let what = [
                "CONNECT FROM 10.\(rng.nextInt(in: 0...254)).\(rng.nextInt(in: 0...254)).\(rng.nextInt(in: 2...254))",
                "SESSION CLOSED", "PORT \(service.port) LISTEN", "CHILD EXITED 0", "TIMEOUT, RESET",
            ]
            return Line(text: prefix + service.daemon + pid + ": " + (rng.pick(what) ?? ""), tone: .dim)
        }
        let system = [
            "CRON[\(rng.nextInt(in: 10...99))]: (ROOT) CMD (SA1 1 1)",
            "SYSLOGD: RESTART",
            "INETD: RELOAD",
            "KERNEL: \(context.os)",
            "UPDATE: SYNC",
            "LPD: QUEUE EMPTY",
        ]
        return Line(text: prefix + (rng.pick(system) ?? ""), tone: .dim)
    }

    // MARK: - The burst from a card

    /// A scrap of code that flies off a card as it hits.
    static func token(_ rng: inout Xoshiro256StarStar) -> String {
        let tokens = [
            "0X\(hex(UInt8(rng.nextInt(below: 256))))\(hex(UInt8(rng.nextInt(below: 256))))",
            "JMP ESP", "XOR EAX,EAX", "PUSH EBP", "INT 80H", "NOP NOP", "SYN", "ACK", "RET", "0XBFFF",
            "CALL", "EXEC", "\\X90\\X90",
        ]
        return rng.pick(tokens) ?? "NOP"
    }

    static func hex(_ byte: UInt8) -> String {
        String(byte, radix: 16, uppercase: true).leftPadded(to: 2, with: "0")
    }

    static func port(_ rng: inout Xoshiro256StarStar, _ context: Context) -> Int {
        rng.pick(context.services)?.port ?? 23
    }

    /// `HH:MM:SS` for a fake clock in seconds.
    static func clock(_ seconds: Int) -> String {
        let hours = (seconds / 3600) % 24
        let minutes = (seconds / 60) % 60
        return [hours, minutes, seconds % 60].map { String($0).leftPadded(to: 2, with: "0") }.joined(separator: ":")
    }
}

extension String {
    /// The string with `pad` in front until it is `width` long.
    func leftPadded(to width: Int, with pad: Character) -> String {
        String(repeating: pad, count: Swift.max(0, width - count)) + self
    }
}
