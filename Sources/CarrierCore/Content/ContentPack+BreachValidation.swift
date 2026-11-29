extension ContentPack {
    /// The run: real servers, real programs, and an offer the pool can fill.
    func validateBreachRun(_ breach: BreachContent) -> [ContentError] {
        var errors: [ContentError] = []
        for id in breach.run.pool where breach.card(id) == nil {
            errors.append(.unknownCard(id: id, referencedBy: "breach.run.pool"))
        }
        if breach.run.offered < 1 || breach.run.offered > breach.run.pool.count {
            errors.append(.invalidValue(field: "breach.run", reason: "offered must be from 1 to the size of the pool"))
        }
        if breach.run.servers.isEmpty { errors.append(.emptyList(field: "breach.run.servers")) }
        for role in breach.run.servers where breach.role(role) == nil {
            errors.append(.invalidValue(field: "breach.run.servers", reason: "\"\(role)\" does not exist"))
        }
        return errors
    }

    /// `breach.json`: every name a role, an OS, a card or the sysop uses
    /// must exist, and every card's text must fit in ten words.
    public func validateBreach(_ breach: BreachContent) -> [ContentError] {
        var errors: [ContentError] = []
        errors += duplicates(breach.tags.map(\.id), kind: "breach tag")
        errors += duplicates(breach.cards.map(\.id), kind: "breach card")
        errors += duplicates(breach.access.map(\.id), kind: "breach access")
        errors += duplicates(breach.roles.map(\.id), kind: "breach role")
        let tags = breach.tags.map(\.id)
        let access = breach.access.map(\.id)
        func check(_ names: [String], in known: [String], field: String) {
            for name in names where !known.contains(name) {
                errors.append(.invalidValue(field: field, reason: "\"\(name)\" does not exist"))
            }
        }
        for os in breach.osFamilies {
            check(os.tags + os.services, in: tags, field: "breach.osFamilies.\(os.id)")
        }
        for role in breach.roles {
            check(role.osFamilies, in: breach.osFamilies.map(\.id), field: "breach.roles.\(role.id)")
            if role.sysopEvery < 1 {
                errors.append(.invalidValue(field: "breach.roles.\(role.id)", reason: "sysopEvery must be at least 1"))
            }
        }
        let engine = BreachEngine(content: breach)
        for card in breach.cards {
            let field = "breach.cards.\(card.id)"
            check(card.needed + card.given, in: access, field: field)
            check(card.neededTags + card.oneOfTags, in: tags, field: field)
            let acts =
                !card.given.isEmpty || card.isReveal || card.chips || card.isPrimer || card.isPivot
                || card.daemon != nil || !card.regionHits.isEmpty
            if !acts {
                errors.append(.invalidValue(field: field, reason: "a program must do something"))
            }
            check(card.daemon?.gives ?? [], in: access, field: field)
            if engine.rules(card).split(separator: " ").count > 10 {
                errors.append(.invalidValue(field: field, reason: "its text is over ten words"))
            }
        }
        for intent in breach.sysop.intents {
            check(intent.removes ?? [], in: access, field: "breach.sysop.\(intent.id)")
            check([intent.patches, intent.to].compactMap(\.self), in: tags, field: "breach.sysop.\(intent.id)")
        }
        for id in breach.starterDeck where breach.card(id) == nil {
            errors.append(.unknownCard(id: id, referencedBy: "breach.starterDeck"))
        }
        errors += validateBreachRun(breach)
        errors += validateBreachRegions(breach)
        if breach.prizes.isEmpty { errors.append(.emptyList(field: "breach.prizes")) }
        if breach.starterDeck.isEmpty { errors.append(.emptyList(field: "breach.starterDeck")) }
        if breach.energy < 1 || breach.handSize < 1 || breach.ram < 1 || breach.loudAlarm < 0
            || breach.password.weak < 1 || breach.password.strong < 1
        {
            errors.append(
                .invalidValue(
                    field: "breach", reason: "energy, handSize, ram and passwords at least 1, loudAlarm not negative"))
        }
        if breach.aftermath.quietAlarm > breach.aftermath.loudAlarm {
            errors.append(.invalidValue(field: "breach.aftermath", reason: "quietAlarm <= loudAlarm"))
        }
        for role in breach.roles
        where role.osFamilies.isEmpty || role.services.min > role.services.max
            || role.ownedNeighbours.min < 0 || role.ownedNeighbours.min > role.ownedNeighbours.max
        {
            errors.append(
                .invalidValue(
                    field: "breach.roles.\(role.id)", reason: "needs an OS, services and neighbours min <= max"))
        }
        let mostOwned = breach.roles.map(\.ownedNeighbours.max).max() ?? 0
        for card in breach.cards {
            if card.neededOwned > mostOwned {
                errors.append(
                    .invalidValue(field: "breach.cards.\(card.id)", reason: "needs more neighbours than any role"))
            }
            if let daemon = card.daemon, (daemon.chipPerTurn ?? 1) < 1 || (daemon.afterTurns ?? 1) < 1 {
                errors.append(.invalidValue(field: "breach.cards.\(card.id)", reason: "a daemon acts at least 1"))
            }
        }
        // The sysop needs a move for a breach with no access yet.
        if !breach.sysop.intents.contains(where: { $0.minDepth == 0 }) {
            errors.append(.invalidValue(field: "breach.sysop", reason: "needs a move with minDepth 0"))
        }
        return errors + validateRigs(breach)
    }

    /// The rig panels: relic slots not negative, every role drawing its
    /// hardware from orgs, OS families and lines that exist, and every
    /// reveal at a depth of the chain.
    private func validateRigs(_ breach: BreachContent) -> [ContentError] {
        var errors: [ContentError] = []
        let slots = breach.rig.parts.map(\.slot)
        if breach.rig.relicSlots < 0 || slots.isEmpty || Set(slots).count != slots.count {
            errors.append(.invalidValue(field: "breach.rig", reason: "needs parts in distinct slots, relicSlots >= 0"))
        }
        for part in breach.rig.parts {
            if part.slot == "CPU" && !hardware.cpus.contains(where: { $0.name == part.name }) {
                errors.append(.unknownCPU(name: part.name, referencedBy: "breach.rig"))
            }
            if part.slot == "MODEM" && !hardware.modems.contains(where: { $0.name == part.name }) {
                errors.append(.unknownModem(name: part.name, referencedBy: "breach.rig"))
            }
        }
        let rigRoles = breach.serverRig.roles.map(\.role)
        if Set(rigRoles).count != rigRoles.count {
            errors.append(.invalidValue(field: "breach.serverRig", reason: "one entry per role"))
        }
        for role in breach.roles {
            let field = "breach.serverRig.\(role.id)"
            guard let tables = breach.serverRig.role(role.id) else {
                errors.append(.invalidValue(field: field, reason: "every role needs its hardware"))
                continue
            }
            if tables.orgs.isEmpty || tables.ramMB.isEmpty || tables.lines.isEmpty
                || tables.ramMB.contains(where: { $0 < 1 })
            {
                errors.append(.invalidValue(field: field, reason: "needs orgs, ramMB above 0 and lines"))
            }
            for org in tables.orgs where !orgs.contains(where: { $0.id == org }) {
                errors.append(.invalidValue(field: field, reason: "no org \"\(org)\" in orgs.json"))
            }
            for line in tables.lines where !hardware.modems.contains(where: { $0.name == line }) {
                errors.append(.unknownModem(name: line, referencedBy: field))
            }
            for os in role.osFamilies where !osFamilies.contains(where: { $0.id == os && !$0.cpus.isEmpty }) {
                errors.append(.unknownOSFamily(id: os, referencedBy: field))
            }
        }
        for reveal in breach.serverRig.reveal where !(0...breach.maxDepth).contains(reveal.depth) {
            errors.append(.invalidValue(field: "breach.serverRig.reveal", reason: "a depth of the chain"))
        }
        return errors
    }

    /// The region breach (addendum 05): each region's access exists, every
    /// card's hits name a region, and the window can be won.
    func validateBreachRegions(_ breach: BreachContent) -> [ContentError] {
        guard let regions = breach.regions else { return [] }
        var errors: [ContentError] = []
        let ids = regions.list.map(\.id)
        errors += duplicates(ids, kind: "breach region")
        for region in regions.list where breach.accessDefinition(region.access) == nil {
            errors.append(
                .invalidValue(field: "breach.regions.\(region.id)", reason: "\"\(region.access)\" does not exist"))
        }
        let engine = BreachEngine(content: breach)
        if regions.pool.isEmpty { errors.append(.emptyList(field: "breach.regions.pool")) }
        for id in regions.pool where breach.card(id) == nil {
            errors.append(.unknownCard(id: id, referencedBy: "breach.regions.pool"))
        }
        for card in breach.cards {
            if engine.regionRules(card).split(separator: " ").count > 10 {
                errors.append(
                    .invalidValue(field: "breach.cards.\(card.id)", reason: "its region text is over ten words"))
            }
            for hit in card.regionHits + (card.daemon?.turnHits ?? []) where !ids.contains(hit.region) || hit.amount < 1
            {
                errors.append(
                    .invalidValue(field: "breach.cards.\(card.id)", reason: "a hit on \"\(hit.region)\" is not valid"))
            }
        }
        if regions.openingHand < 0 || regions.drawPerTurn < 0 || regions.maxHand < 1
            || regions.maxHand < regions.openingHand + regions.drawPerTurn || regions.startEnergy < 1
            || regions.maxEnergy < regions.startEnergy
        {
            errors.append(
                .invalidValue(field: "breach.regions", reason: "the hand and energy numbers must be playable"))
        }
        if regions.window < 1 || regions.hold < 1 || regions.hold > regions.list.count {
            errors.append(.invalidValue(field: "breach.regions", reason: "window and hold must be winnable"))
        }
        return errors
    }
}
