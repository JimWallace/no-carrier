/// How an OS family looks from the terminal during a fight: its network
/// services, its login prompt, its superuser and the words for its KERNEL.
/// The fight screen shows these beside each layer (`LayerReadout`); the
/// `services` flag also makes `services` a rule.
public struct OSTerminal: Codable, Sendable, Equatable {
    /// `21 FTP`: a port, a space, a name. In the order damage opens them.
    public var services: [String]
    /// What AUTH shows before the player holds an account (`LOGIN:`).
    public var login: String
    /// What AUTH shows once it is breached (`ROOT`).
    public var superuser: String
    /// The KERNEL's three states: intact, damaged, breached.
    public var kernel: [String]

    public init(services: [String], login: String, superuser: String, kernel: [String]) {
        self.services = services
        self.login = login
        self.superuser = superuser
        self.kernel = kernel
    }

    /// The port of a service entry: `21` for `21 FTP`.
    public static func port(of service: String) -> String {
        String(service.prefix { $0 != " " })
    }
}
