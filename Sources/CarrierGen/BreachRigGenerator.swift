public import CarrierCore

/// Draws a breach server's hardware and owner from the shared tables: an
/// org and a hostname (`orgs.json`), a CPU its OS runs on
/// (`os_families.json`), and the role's memory and lines (`breach.json`,
/// `serverRig`). It draws from its own child seed, so the breach's own
/// draws never move.
public struct BreachRigGenerator: Sendable {
    public let content: ContentPack

    public init(content: ContentPack) {
        self.content = content
    }

    /// The hardware for `server`, or nil when a table it needs is missing
    /// or empty (validation rules both out for the bundled content).
    public func generate(seed: UInt64, server: BreachServer) -> BreachServerRig? {
        guard let tables = content.breach?.serverRig.role(server.roleID),
            let family = content.osFamilies.first(where: { $0.id == server.osID })
        else { return nil }
        var rng = Xoshiro256StarStar(seed: Seed.derive(seed, "rig"))
        let orgs = content.orgs.filter { tables.orgs.contains($0.id) }
        guard let org = rng.pick(orgs), let firstName = rng.pick(org.firstNames),
            let secondName = rng.pick(org.secondNames),
            let host = try? MachineGenerator(content: content).makeHostname(
                org: org, firstName: firstName, rng: &rng),
            let cpu = rng.pick(family.cpus),
            let ramMB = rng.pick(tables.ramMB), let line = rng.pick(tables.lines)
        else { return nil }
        return BreachServerRig(
            org: firstName + " " + secondName, host: host, cpu: cpu, ramMB: ramMB, line: line)
    }
}
