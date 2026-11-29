extension FightResolver {
    /// One hit of `amount` to the machine (kickoff §4, "Security layers").
    ///
    /// The hit lands on the current layer. Excess carries from FIREWALL to
    /// AUTH, and is lost when AUTH breaches: it stops at KERNEL. KERNEL takes
    /// only `kernelOnly` damage (PAYLOAD), and PAYLOAD hurts nothing else.
    mutating func hit(_ amount: Int, kernelOnly: Bool = false, modifier: DamageModifier? = nil) {
        let open = fight.openServices(content: content)
        hitLayers(amount, kernelOnly: kernelOnly, modifier: modifier)
        reportPorts(since: open)
    }

    /// The `services` flag: a port that damage opened, or that HARDEN
    /// closed, is a rule outcome (it gates `needsOpenPort` cards), so it
    /// gets an event. Off, the readout alone shows it.
    mutating func reportPorts(since open: [String]) {
        guard flags[.services] else { return }
        let now = fight.openServices(content: content)
        for service in now.dropFirst(open.count) { emit(.portOpened(service: service)) }
        for service in open.dropFirst(now.count) { emit(.portClosed(service: service)) }
    }

    private mutating func hitLayers(_ amount: Int, kernelOnly: Bool, modifier: DamageModifier?) {
        var remaining = max(0, amount)
        if remaining == 0, let index = fight.currentLayerIndex,
            (fight.machine.layers[index].kind == .kernel) == kernelOnly
        {
            // A hit reduced to nothing still shows, so the player sees why.
            emit(.damageDealt(layer: fight.machine.layers[index].kind, amount: 0, modifier: modifier))
            return
        }
        while remaining > 0, let index = fight.currentLayerIndex {
            let kind = fight.machine.layers[index].kind
            if (kind == .kernel) != kernelOnly {
                if kind == .kernel { emit(.kernelBlocked(amount: remaining)) }
                return
            }
            let dealt = min(remaining, fight.machine.layers[index].hp)
            fight.machine.layers[index].hp -= dealt
            remaining -= dealt
            emit(.damageDealt(layer: kind, amount: dealt, modifier: modifier))
            guard fight.machine.layers[index].isBreached else { return }
            emit(.layerBreached(layer: kind))
            guard kind == .firewall else { return }
        }
    }

    /// The `accounts` flag: each account held adds to exploit hits on AUTH.
    var accountBonus: Int {
        guard flags[.accounts], fight.currentLayer == .auth else { return 0 }
        return fight.accounts.count * tuning.accounts.authBonus
    }

    /// An exploit's hit after its modifiers: KEYLOGGER's and the accounts'
    /// bonuses first, then
    /// the weakness or resistance percent, rounded down. A tag the OS is
    /// weak to beats one it resists.
    func exploitDamage(_ base: Int, card: CardDefinition) -> (amount: Int, modifier: DamageModifier?) {
        guard card.type == .exploit else { return (base, nil) }
        let boosted = base + exploitBonus + accountBonus
        if card.tags.contains(where: fight.machine.weak.contains) {
            return (boosted * tuning.weakPercent / 100, .weak)
        }
        if card.tags.contains(where: fight.machine.resist.contains) {
            return (boosted * tuning.resistPercent / 100, .resist)
        }
        return (boosted, nil)
    }
}
