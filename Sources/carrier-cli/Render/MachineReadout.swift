import CarrierCore

/// A generated machine as `carrier gen` prints it.
enum MachineReadout {
    static func lines(for machine: Machine, content: ContentPack) -> [String] {
        var lines: [String] = []
        lines += Text.wrap("\(machine.osName) \(machine.osVersion) // \(machine.orgName)")
        lines += Text.wrap(machine.hostname)
        lines += Text.wrap("\(machine.cpu.name)  \(machine.ramMB)MB  \(machine.modem.name)")
        let iceNames = machine.ice.map { content.iceDefinition($0)?.name ?? $0 }
        lines += Text.wrap("\(machine.role.label) \(machine.orgKind)  ICE: \(iceNames.joined(separator: ", "))")
        lines += Text.wrap(machine.layers.map { "\($0.kind.label) \($0.hp)" }.joined(separator: "  "))
        lines += Text.wrap("WEAK: \(tags(machine.weak))  RESIST: \(tags(machine.resist))")
        lines.append(">DIR")
        for path in machine.filesystem {
            lines += Text.wrap(path, indent: "  ")
        }
        return lines
    }

    static func tags(_ tags: [ExploitTag]) -> String {
        tags.isEmpty ? "-" : tags.map(\.label).joined(separator: ", ")
    }
}
