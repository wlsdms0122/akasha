//
//  StayPair.swift
//  Akasha
//

/// Two stays of one stage the `travel` check and the `route` question compare, with the stage's other stays.
struct StayPair {
    // MARK: - Property
    let first: Whereabout
    let second: Whereabout
    /// The stage's stays other than the two.
    let others: [Whereabout]
    
    /// The two stays.
    var stays: (first: Whereabout, second: Whereabout) {
        (first: first, second: second)
    }
    
    // MARK: - Initializer
    init(first: Whereabout, second: Whereabout, others: [Whereabout]) {
        self.first = first
        self.second = second
        self.others = others
    }
    
    // MARK: - Public
    /// The most time between the two stays over the histories, as a length's `most`; `nil` where it is unbounded. In a
    /// history in which a stay does not end it is never before the other, and one with no start is never after it.
    func gap(in history: History) -> Bound? {
        var most = Bound(0)
        for (earlier, later) in [(first, second), (second, first)] {
            guard let ending = earlier.ending, let from = later.from else { continue }
            guard let distance = history.holding(ending.atoms)?.distance(fromNode: ending.node, toNode: from) else {
                continue
            }
            guard let bound = distance.most else { return nil }
            
            if most.isTighter(than: bound) {
                most = bound
            }
        }
        
        return most
    }
    
    /// The means the trip between the two may have: where one stay ends by the other's start in every history, the
    /// later's `means` where none of the stage's other stays may lie between and none where the later has none;
    /// otherwise none or the `means` of either.
    func means(in history: History) -> [CodePointString?] {
        func mayPrecede(_ from: Int?, _ to: Int?) -> Bool {
            guard let from, let to else { return false }
            
            return history.mayPrecede(from, to)
        }
        guard let order = order(in: history) else {
            var means: [CodePointString?] = [nil]
            for byMeans in [first.means, second.means] where byMeans != nil && !means.contains(byMeans) {
                means.append(byMeans)
            }
            
            return means
        }
        guard let means = order.later.means else { return [nil] }
        
        let isAlone = others.allSatisfy { other in
            !mayPrecede(order.earlier.to, other.from) || !mayPrecede(other.to, order.later.from)
        }
        
        return isAlone ? [means] : [nil, means]
    }
    
    // MARK: - Private
    /// The stay that ends by the other's start in every history, and the other; `nil` where neither does.
    private func order(in history: History) -> (earlier: Whereabout, later: Whereabout)? {
        [(first, second), (second, first)].first { earlier, later in
            guard isEnded(earlier, in: history), let to = earlier.to, let from = later.from else { return false }
            
            return history.mustPrecede(to, from)
        }.map { (earlier: $0.0, later: $0.1) }
    }
    
    /// Whether the stay ends in every history: a lasting stay with a truth node of whether it ends where that node is
    /// true in every history.
    private func isEnded(_ stay: Whereabout, in history: History) -> Bool {
        guard let isCut = stay.isCut else { return stay.to != nil }
        guard let least = history.distance(fromNode: 0, toNode: isCut)?.least else { return false }
        
        return least.value > 0 || least.value == 0 && least.isStrict
    }
}
