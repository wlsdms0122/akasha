//
//  FitReader.swift
//  Akasha
//

// Where a point can lie with the constraints its own event's `time`, `duration` and `end` put on it left out and every
// other constraint kept, such that the world passes the time and checks stages (AKASHA-6, Fit).
//
// Where every constraint is a difference, each solution of the network is a minimal simple temporal network, which
// leaves the point exactly one stretch, so their union is exactly where the time stage lets it lie. Pinning the point
// at an instant t makes the most a node `b` lies after a node `a` in a solution the least of what it was, the most `a`
// lies before instant 0 plus t plus the most `b` lies after the point, and the most the point lies after `a` less t
// plus the most `b` lies after instant 0. The `travel` check compares such distances between the nodes of stays,
// stages and explained moves with 0 and with the least travel of routes, so its outcome changes only at an instant
// where one of those two terms meets one of those thresholds, or where a solution starts or stops leaving the point a
// place. At each such instant, and over each stretch between two of them, the outcome is one, so the check is run
// once on each, with the point held there.
struct FitReader {
    // MARK: - Property
    private let stage: TimeStage
    private let point: TimePoint
    
    // The reference calendar, in which stretches are written.
    var reference: CalendarGrid? {
        stage.reference
    }
    
    // MARK: - Initializer
    init(canon: Canon, point: TimePoint, visitLimit: Int = TimeNetwork.visitLimit) {
        self.stage = TimeStage(canon: canon, visitLimit: visitLimit, released: point)
        self.point = point
    }
    
    // MARK: - Public
    // The stretches within `window`, as instants after instant 0 of the reference calendar.
    func stretches(within window: DistanceRange) -> FitOutcome {
        guard let node = stage.node(of: point) else { return .undecided }
        
        let network = stage.network()
        let constraints = stage.constraints
        let isPlain = constraints.allSatisfy { constraint in
            constraint.alternatives.allSatisfy { atoms in atoms.allSatisfy(isDifference) }
        }
        guard let solutions = network.exhaustiveSolutions() else { return .undecided }
        // Every tightening holds in every placement, so a search that visits every choice and finds none proves none.
        guard !solutions.isEmpty else { return .stretches([]) }
        
        // Beyond differences the solver's bounds hold in every placement but may be looser than the placements, so
        // neither the stretches nor whether infinitely many go on without end are found.
        guard isPlain else { return .undecided }
        
        let ranges = solutions.map { $0.distance(from: 0, to: node) }
        
        let feasible = merged(ranges.compactMap { clipped($0, to: window) })
        guard !feasible.isEmpty else { return .stretches([]) }
        guard let cuts = cuts(of: node, in: solutions, window: window) else { return .undecided }
        
        var stretches: [DistanceRange] = []
        for interval in feasible {
            var run: DistanceRange?
            for piece in pieces(of: interval, at: cuts) {
                guard let isFit = isFit(node, in: piece, network: network) else { return .undecided }
                
                if isFit {
                    run = run.map { DistanceRange(least: $0.least, most: piece.most) } ?? piece
                } else if let current = run {
                    stretches.append(current)
                    run = nil
                }
            }
            if let run {
                stretches.append(run)
            }
        }
        
        return .stretches(stretches)
    }
    
    // MARK: - Private
    // The instants at which the outcome of the checks may change, in ascending order; `nil` where one leaves `Int`'s
    // range.
    private func cuts(of node: Int, in solutions: [DistanceMatrix], window: DistanceRange) -> [Int]? {
        let history = stage.history(of: solutions)
        let nodes = checkedNodes(of: history).union([node])
        let travel = history.travel
        let thresholds = Set([0] + travel.routes.indices.compactMap { travel.least(ofRoute: $0)?.value })
        var cuts = Set([window.least?.value, window.most?.value].compactMap { $0 })
        for solution in solutions {
            let range = solution.distance(from: 0, to: node)
            cuts.formUnion([range.least?.value, range.most?.value].compactMap { $0 })
            for first in nodes {
                for second in nodes {
                    let beforeZero = value(solution.most(from: first, to: 0))
                    let afterPoint = value(solution.most(from: node, to: second))
                    let toPoint = value(solution.most(from: first, to: node))
                    let afterZero = value(solution.most(from: 0, to: second))
                    for threshold in thresholds {
                        do {
                            if let beforeZero, let afterPoint {
                                cuts.insert(try threshold.subtracting(try beforeZero.adding(afterPoint)))
                            }
                            if let toPoint, let afterZero {
                                cuts.insert(try toPoint.adding(afterZero).subtracting(threshold))
                            }
                        } catch {
                            return nil
                        }
                    }
                }
            }
        }
        
        return cuts.sorted()
    }
    
    // The nodes the `travel` check reads: each stay's ends, each explained move's start and each stage's start and
    // stop in every branch.
    private func checkedNodes(of history: History) -> Set<Int> {
        var nodes = Set<Int>()
        for stay in history.stays.all {
            nodes.formUnion([stay.from, stay.to])
            if stay.isExplained, let start = history.node(of: .event(stay.event, .start)) {
                nodes.insert(start)
            }
        }
        for branch in history.map.branches {
            for frame in history.map.reading(in: branch).frames.values {
                nodes.formUnion([frame.start, frame.stop].compactMap { $0 })
            }
        }
        
        return nodes
    }
    
    // The interval cut at each of `cuts` inside it: each cut alone, and each stretch between two, in time order.
    private func pieces(of interval: DistanceRange, at cuts: [Int]) -> [DistanceRange] {
        let inner = cuts.filter { cut in
            (interval.least.map { cut > $0.value } ?? true) && (interval.most.map { cut < $0.value } ?? true)
        }
        var pieces: [DistanceRange] = []
        if let least = interval.least, !least.isStrict {
            pieces.append(instant(least.value))
        }
        var previous = interval.least?.value
        for cut in inner {
            pieces.append(between(previous, cut))
            pieces.append(instant(cut))
            previous = cut
        }
        let last = interval.most?.value
        if previous.flatMap({ start in last.map { start < $0 } }) ?? true {
            pieces.append(between(previous, last))
        }
        if let most = interval.most, !most.isStrict, interval.least.map({ $0.value < most.value }) ?? true {
            pieces.append(instant(most.value))
        }
        
        return pieces
    }
    
    // Whether the world passes the time and checks stages with the point held within `piece`; `nil` where the
    // search for its solutions is cut or finds too many.
    private func isFit(_ node: Int, in piece: DistanceRange, network: TimeNetwork) -> Bool? {
        var atoms: [TimeAtom] = []
        if let most = piece.most {
            atoms.append(.difference(from: 0, to: node, most: most))
        }
        if let least = piece.least {
            guard let value = try? least.value.negated() else { return nil }
            
            atoms.append(.difference(from: node, to: 0, most: Bound(value, isStrict: least.isStrict)))
        }
        guard let solutions = network.adding([TimeConstraint(atoms)]).exhaustiveSolutions() else { return nil }
        guard !solutions.isEmpty else { return false }
        
        return TravelCheck(history: stage.history(of: solutions)).reasons().isEmpty
    }
    
    // The ranges joined where they overlap or meet at an instant one of them holds, in time order.
    private func merged(_ ranges: [DistanceRange]) -> [DistanceRange] {
        var result: [DistanceRange] = []
        for range in ranges.sorted(by: startsBefore) {
            guard let last = result.last, isTouching(last, range) else {
                result.append(range)
                continue
            }
            
            let most = last.most.flatMap { own in range.most.map { own.isTighter(than: $0) ? $0 : own } }
            result[result.count - 1] = DistanceRange(least: last.least, most: most)
        }
        
        return result
    }
    
    // The instants the range and the window both hold; `nil` where none.
    private func clipped(_ range: DistanceRange, to window: DistanceRange) -> DistanceRange? {
        let least = [range.least, window.least].compactMap { $0 }.max { isLooserLeast($0, than: $1) }
        let most = [range.most, window.most].compactMap { $0 }.min { $0.isTighter(than: $1) }
        guard let least, let most else { return DistanceRange(least: least, most: most) }
        guard least.value < most.value || least.value == most.value && !least.isStrict && !most.isStrict else {
            return nil
        }
        
        return DistanceRange(least: least, most: most)
    }
    
    private func startsBefore(_ first: DistanceRange, _ second: DistanceRange) -> Bool {
        guard let other = second.least else { return false }
        guard let own = first.least else { return true }
        
        return isLooserLeast(own, than: other)
    }
    
    // Whether a least bound allows instants another does not: a lower value, or the same one held.
    private func isLooserLeast(_ bound: Bound, than other: Bound) -> Bool {
        bound.value < other.value || bound.value == other.value && !bound.isStrict && other.isStrict
    }
    
    // Whether the later range starts no later than the earlier ends, with no instant between them that neither holds.
    private func isTouching(_ earlier: DistanceRange, _ later: DistanceRange) -> Bool {
        guard let most = earlier.most, let least = later.least else { return true }
        
        return least.value < most.value || least.value == most.value && !(least.isStrict && most.isStrict)
    }
    
    // The instants strictly between the two, unbounded on a side that is `nil`.
    private func between(_ start: Int?, _ end: Int?) -> DistanceRange {
        DistanceRange(least: start.map { Bound($0, isStrict: true) }, most: end.map { Bound($0, isStrict: true) })
    }
    
    private func instant(_ value: Int) -> DistanceRange {
        DistanceRange(least: Bound(value), most: Bound(value))
    }
    
    // A bound's value, `nil` where it is unbounded or held at the least value, as no instant lies there.
    private func value(_ bound: Bound?) -> Int? {
        guard let bound, bound.value != Int.min else { return nil }
        
        return bound.value
    }
    
    private func isDifference(_ atom: TimeAtom) -> Bool {
        switch atom {
        case .difference, .never:
            return true
            
        case .alignment, .step, .link, .unknown:
            return false
        }
    }
}
