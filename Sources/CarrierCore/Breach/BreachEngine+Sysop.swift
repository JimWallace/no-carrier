/// The sysop's plan in the region breach: which cards from its hand it
/// plays, and where, within its energy. It sees what the player has played,
/// except HIDDEN programs, and plays where it hurts most: its strongest
/// answer first. No randomness: ties go to the leftmost region.
extension BreachEngine {
    func sysopPlan(_ state: BreachState) -> [BreachSysopPlay] {
        guard let board = state.board, let contest = content.regions else { return [] }
        var energy = board.sysopEnergy
        var extraICE = Array(repeating: 0, count: board.regions.count)
        var plannedICE = Array(repeating: 0, count: board.regions.count)
        let slots = contest.slots
        var trapped = board.regions.map(\.trapped)
        var plays: [BreachSysopPlay] = []
        let order: [BreachSysopCard.Operation] = [.kill, .ice, .weaken, .trap, .alarm]
        let hand = board.sysopHand.enumerated().compactMap { position, instance in
            contest.sysopCard(instance.cardID).map { (instance, $0, position) }
        }
        .sorted { lhs, rhs in
            let left = order.firstIndex(of: lhs.1.op) ?? order.count
            let right = order.firstIndex(of: rhs.1.op) ?? order.count
            if left != right { return left < right }
            return lhs.1.cost != rhs.1.cost ? lhs.1.cost > rhs.1.cost : lhs.2 < rhs.2
        }
        .map { ($0.0, $0.1) }
        for (instance, card) in hand where card.cost <= energy {
            func margin(_ region: Int) -> Int {
                power(of: region, player: true, in: state, seenBySysop: true)
                    - power(of: region, player: false, in: state) - extraICE[region]
            }
            var best: (region: Int?, score: Int)?
            if !card.needsRegion {
                best = (nil, 1)
            } else {
                for region in board.regions.indices {
                    if card.op == .ice && board.regions[region].ice.count + plannedICE[region] >= slots { continue }
                    let score = sysopScore(
                        card, region: region, margin: margin(region), trapped: trapped[region], state)
                    if score > 0, score > (best?.score ?? 0) { best = (region, score) }
                }
            }
            guard let choice = best else { continue }
            plays.append(BreachSysopPlay(card: instance, region: choice.region))
            energy -= card.cost
            if let region = choice.region {
                if card.op == .ice {
                    extraICE[region] += card.amount ?? 0
                    plannedICE[region] += 1
                }
                if card.op == .trap { trapped[region] = true }
            }
        }
        return plays
    }

    /// How much the sysop wants `card` in `region`; 0 or less: not there.
    private func sysopScore(
        _ card: BreachSysopCard, region: Int, margin: Int, trapped: Bool, _ state: BreachState
    ) -> Int {
        guard let programs = state.board?.regions[region].programs else { return 0 }
        let seen = programs.filter { !$0.hidden }
        let slots = content.regions?.slots ?? 0
        switch card.op {
        case .ice:
            guard (state.board?.regions[region].ice.count ?? 0) < slots else { return 0 }
            // Where the player leads, the closer the race the better; where
            // the sysop already leads, a little to keep it.
            return margin >= 0 ? 60 - margin + ((card.amount ?? 0) > margin ? 30 : 0) : max(1, 10 + margin)
        case .kill:
            guard !seen.contains(where: { ability(of: $0)?.op == .protect }) else { return 0 }
            let strongest = seen.map(\.power).max() ?? 0
            return strongest >= 2 ? strongest * 10 + margin : 0
        case .weaken:
            return seen.count >= 2 ? seen.count * (card.amount ?? 0) * 5 : 0
        case .trap:
            // Where the player is behind but close: where they will play next.
            return trapped ? 0 : max(1, 20 - abs(margin + 1))
        case .alarm:
            return 1
        }
    }
}
