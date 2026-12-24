//
//  PointProjection.swift
//  Akasha
//

/// The projection of a network onto one node: the instants at which some placement puts it. A search with the node held
/// within an interval finds none left there, or an alternative, whose placements on the starts one of them lies on put
/// the node anywhere in an interval, as a linear relaxation is convex (`ComponentNetwork.placedRange(of:)`). Each is
/// decided and the rest searched again, until `fit_searches` searches are spent. What is left is undecided.
struct PointProjection {
    // MARK: - Property
    /// The component of the node, and its number there.
    private let network: ComponentNetwork
    private let node: Int
    /// The outcome of the other components, whose placements combine with every one of this.
    private let others: SearchOutcome
    
    // MARK: - Initializer
    init(of network: TimeNetwork, onto node: Int) {
        (self.network, self.node, self.others) = network.component(holding: node)
    }
    
    // MARK: - Public
    func answer(within window: CellSet) -> FitAnswer {
        guard others != .empty else { return FitAnswer(stretches: .empty) }
        
        // Beyond linear constraints a side left unbounded may hold infinitely many stretches, so the window is held to
        // the node's range first, and a side left after that is searched for being empty alone.
        var open: [(interval: CellInterval, isSide: Bool)]
        if network.holdsLinearAtoms || window.intervals.allSatisfy(\.isBounded) {
            open = window.intervals.map { (interval: $0, isSide: false) }
        } else {
            guard let range = network.solutions().distance(from: 0, to: node) else {
                return FitAnswer(stretches: .empty)
            }
            
            open = window.intersection(CellSet([range])).intervals.map { (interval: $0, isSide: false) }
        }
        var sure = CellSet.empty
        var undecided = CellSet.empty
        var searches = 0
        let limits = ResourceLimits.current
        while !open.isEmpty, limits.allows(searches + 1, within: .fitSearches) {
            let (interval, isSide) = open.removeFirst()
            searches += 1
            let held = network.adding(nodes: 0, fixed: interval.atoms(holding: node), choices: [], defined: [])
            guard held.hasHistory else { continue }
            guard !isSide, let (cells, isSure) = decided(by: held) else {
                if !isSide, let halves = interval.halves {
                    open += halves.map { (interval: $0, isSide: false) }
                } else {
                    undecided = undecided.union(CellSet(intervals: [interval]))
                }
                continue
            }
            
            if isSure {
                sure = sure.union(CellSet(intervals: [cells]))
            } else {
                undecided = undecided.union(CellSet(intervals: [cells]))
            }
            open += interval.subtracting(cells).map { rest in
                (interval: rest, isSide: !rest.isBounded && !network.holdsLinearAtoms)
            }
        }
        
        return FitAnswer(
            stretches: sure,
            undecided: undecided.union(CellSet(intervals: open.map(\.interval))).subtracting(sure)
        )
    }
    
    // MARK: - Private
    /// The cells an alternative of the network held within an interval decides, and whether the node can lie at each
    /// instant of them. It is not known to where a placement of every constraint is known for none of the interval, and
    /// one is left at some instant of each cell; `nil` where the searches build no placement.
    private func decided(by network: ComponentNetwork) -> (cells: CellInterval, isSure: Bool)? {
        let certain = others == .found ? network.certain : nil
        if let range = certain?.placedRange(of: node) {
            return CellInterval(within: range).map { (cells: $0, isSure: true) }
                ?? (cells: CellInterval(covering: range), isSure: false)
        }
        guard certain?.hasHistory != true, let range = network.placedRange(of: node) else { return nil }
        
        return (cells: CellInterval(covering: range), isSure: false)
    }
}
