//
//  FitReader.swift
//  Akasha
//

/// Where a point can lie with the constraints its own event's `time`, `duration` and `end` put on it left out: the
/// instants at which some history puts it and, for each pair of stays, some history in which the pair does not fail
/// `travel` does. Each pair is judged over the histories on its own, so the histories may differ from pair to pair, and
/// the answer is the intersection of the projections onto the point (`PointProjection`).
struct FitReader {
    // MARK: - Property
    private let phase: TimePhase
    private let point: TimePoint
    
    /// The reference calendar, in which stretches are written.
    var reference: CalendarGrid? {
        phase.reference
    }
    
    // MARK: - Initializer
    init(canon: Canon, point: TimePoint) {
        self.phase = TimePhase(canon: canon, released: point)
        self.point = point
    }
    
    // MARK: - Public
    /// The stretches within `window`, as instants after instant 0 of the reference calendar. An answer that leaves none
    /// undecided is exact, whatever work behind it stopped at a limit.
    func answer(within window: DistanceRange) -> FitAnswer {
        ResourceLimits.current.disregarding(where: \.undecided.isEmpty) { answer(within: CellSet([window])) }
    }
    
    // MARK: - Private
    private func answer(within window: CellSet) -> FitAnswer {
        // No record places the point, so nothing but the checks holds it.
        guard let node = phase.node(of: point) else { return FitAnswer(stretches: .empty, undecided: window) }
        
        let network = phase.openNetwork()
        var result = PointProjection(of: phase.network(), onto: node).answer(within: window)
        let supervaluation = phase.supervaluation()
        for (pair, key, branch) in phase.pairs {
            guard let hull = result.possible.hull else { break }
            
            let within = TimeConstraint(hull.atoms(holding: node))
            guard supervaluation.outcome(ofFailing: pair, of: key, in: branch, adding: [within]) != .empty else {
                continue
            }
            
            let passing = supervaluation.passing(pair, of: key, in: branch) { added in
                PointProjection(of: network.adding(added), onto: node).answer(within: result.possible)
            }
            result = result.intersected(with: passing)
        }
        
        return result
    }
}
