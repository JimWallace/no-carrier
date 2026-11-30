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
                || card.daemon != nil || card.power != nil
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
        errors += validateBreachContest(breach)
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

    /// The region breach (addendum 05): its decks name cards that exist and
    /// have power, each sysop rig names a role and real sysop cards, and the
    /// numbers can be played.
    func validateBreachContest(_ breach: BreachContent) -> [ContentError] {
        guard let contest = breach.regions else { return [] }
        var errors: [ContentError] = []
        let field = "breach.regions"
        errors += duplicates(contest.rules.map(\.id), kind: "region rule")
        errors += duplicates(contest.sysopCards.map(\.id), kind: "sysop card")
        for id in contest.starterDeck + contest.pool where breach.card(id)?.power == nil {
            errors.append(.invalidValue(field: field, reason: "\"\(id)\" is not a card with power"))
        }
        for rig in contest.sysopRigs {
            if breach.role(rig.role) == nil {
                errors.append(.invalidValue(field: field, reason: "sysop rig role \"\(rig.role)\" does not exist"))
            }
            for id in rig.deck where contest.sysopCard(id) == nil {
                errors.append(.invalidValue(field: field, reason: "sysop card \"\(id)\" does not exist"))
            }
            if rig.startEnergy < 0 || rig.maxEnergy < rig.startEnergy {
                errors.append(.invalidValue(field: field, reason: "sysop rig \(rig.role): energy must ramp up"))
            }
        }
        errors += duplicates(contest.sysopTraits.map(\.id), kind: "sysop trait")
        for rig in contest.sysopRigs {
            for id in rig.traitPool where contest.trait(id) == nil {
                errors.append(.invalidValue(field: field, reason: "sysop trait \"\(id)\" does not exist"))
            }
            if rig.traits < 0 || rig.traits > rig.traitPool.count {
                errors.append(.invalidValue(field: field, reason: "sysop rig \(rig.role): more traits than its pool"))
            }
        }
        errors += validateSysopTraits(contest, breach: breach)
        for intel in contest.intel where intel.traits < 0 {
            errors.append(.invalidValue(field: field, reason: "intel for \(intel.region) reveals fewer than 0 traits"))
        }
        for intel in contest.intel where !contest.regions.contains(intel.region) {
            errors.append(.invalidValue(field: field, reason: "intel for unknown region \(intel.region)"))
        }
        for role in breach.roles where contest.sysopRig(role.id) == nil {
            errors.append(.invalidValue(field: field, reason: "no sysop rig for role \"\(role.id)\""))
        }
        errors += validateAbilities(breach, contest: contest)
        let engine = BreachEngine(content: breach)
        for card in breach.cards where card.power != nil {
            if engine.regionRules(card).split(separator: " ").count > 12 {
                errors.append(.invalidValue(field: "breach.cards.\(card.id)", reason: "its text is over twelve words"))
            }
        }
        if contest.window < 1 || contest.hold < 1 || contest.hold > contest.regions.count
            || contest.rules.count < contest.regions.count || contest.openingHand < 0 || contest.drawPerTurn < 0
            || contest.maxHand < contest.openingHand + contest.drawPerTurn || contest.startEnergy < 1
            || contest.maxEnergy < contest.startEnergy
        {
            errors.append(.invalidValue(field: field, reason: "the window, hand and energy numbers must be playable"))
        }
        if contest.pool.isEmpty { errors.append(.emptyList(field: "breach.regions.pool")) }
        return errors
    }

    /// Each trait has what its rule needs, appears once per pool, and has
    /// an id no card uses.
    func validateSysopTraits(_ contest: BreachContest, breach: BreachContent) -> [ContentError] {
        var errors: [ContentError] = []
        let field = "breach.regions"
        for rig in contest.sysopRigs where Set(rig.traitPool).count != rig.traitPool.count {
            errors.append(.invalidValue(field: field, reason: "sysop rig \(rig.role): a trait twice in its pool"))
        }
        for trait in contest.sysopTraits {
            let amount = trait.amount ?? 0
            let complete: Bool
            switch trait.op {
            case .ids, .backupTapes: complete = amount > 0
            case .autoPatch: complete = amount > 0 && trait.region.map(contest.regions.contains) == true
            case .secondAdmin: complete = amount > 0 && (trait.turn ?? 0) > 0
            case .lazyAdmin: complete = true
            }
            if !complete {
                errors.append(.invalidValue(field: field, reason: "trait \(trait.id) is missing what its rule needs"))
            }
            if contest.sysopCard(trait.id) != nil || breach.card(trait.id) != nil {
                errors.append(.invalidValue(field: field, reason: "trait \(trait.id) shares an id with a card"))
            }
        }
        return errors
    }

    /// Each region-breach ability has the numbers its rule reads: an amount
    /// above 0 where it counts, and a home card's region on the board.
    func validateAbilities(_ breach: BreachContent, contest: BreachContest) -> [ContentError] {
        var errors: [ContentError] = []
        let counted: [BreachAbility.Operation] = [.steal, .boost, .grow, .perCard, .draw, .energy, .home, .scrub]
        // A `power` amount may be below 0 (a cut): it is checked apart.
        for card in breach.cards {
            guard let ability = card.ability else { continue }
            let field = "breach.cards.\(card.id)"
            if counted.contains(ability.op) && (ability.amount ?? 0) < 1 {
                errors.append(.invalidValue(field: field, reason: "its ability needs an amount above 0"))
            }
            if ability.op == .home && !contest.regions.contains(ability.region ?? "") {
                errors.append(.invalidValue(field: field, reason: "it names a region that is not in the breach"))
            }
            if ability.op == .power {
                errors += validatePower(ability, field: field)
            } else if ability.trigger != nil || ability.target != nil || ability.scale != nil {
                errors.append(
                    .invalidValue(field: field, reason: "only a power ability has a trigger, target or scale"))
            }
            if ability.op != .home && ability.region != nil {
                errors.append(.invalidValue(field: field, reason: "only a home card names a region"))
            }
        }
        return errors
    }

    /// A `power` ability names when, whom and an amount, and counts what
    /// it can: the regions held and the sysop's cards only once, not while
    /// it stands.
    func validatePower(_ ability: BreachAbility, field: String) -> [ContentError] {
        var errors: [ContentError] = []
        guard let trigger = ability.trigger, ability.target != nil, (ability.amount ?? 0) != 0 else {
            return [.invalidValue(field: field, reason: "a power ability needs a trigger, a target and an amount")]
        }
        if !trigger.isOneShot && (ability.scale == .regionHeld || ability.target == .sysop) {
            errors.append(
                .invalidValue(field: field, reason: "an ongoing power ability cannot count regions or cut the sysop"))
        }
        if !trigger.isOneShot && (ability.amount ?? 0) < 0 {
            errors.append(.invalidValue(field: field, reason: "an ongoing power ability only adds"))
        }
        if ability.target == .sysop && (ability.amount ?? 0) > 0 {
            errors.append(.invalidValue(field: field, reason: "a power ability only cuts the sysop's cards"))
        }
        return errors
    }
}
