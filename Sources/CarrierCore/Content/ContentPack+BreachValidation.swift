extension ContentPack {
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
            if card.given.isEmpty && !card.isReveal {
                errors.append(.invalidValue(field: field, reason: "a program must give access or reveal"))
            }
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
        if breach.prizes.isEmpty { errors.append(.emptyList(field: "breach.prizes")) }
        if breach.starterDeck.isEmpty { errors.append(.emptyList(field: "breach.starterDeck")) }
        if breach.energy < 1 || breach.handSize < 1 || breach.dropCost < 0 || breach.loudAlarm < 0 {
            errors.append(.invalidValue(field: "breach", reason: "energy and handSize at least 1, costs not negative"))
        }
        for role in breach.roles where role.osFamilies.isEmpty || role.services.min > role.services.max {
            errors.append(
                .invalidValue(field: "breach.roles.\(role.id)", reason: "needs an OS and services min <= max"))
        }
        // The sysop needs a move for a breach with no access yet.
        if !breach.sysop.intents.contains(where: { $0.minDepth == 0 }) {
            errors.append(.invalidValue(field: "breach.sysop", reason: "needs a move with minDepth 0"))
        }
        return errors
    }
}
