//
//  FitReader.swift
//  Akasha
//

/// Where a point can lie with the constraints its own event's `time`, `duration` and `end` put on it left out and every
/// other constraint kept, such that the world passes the time and checks stages (AKASHA-6, Fit).
///
/// Where every constraint is a difference, each solution of the network is a minimal simple temporal network, which
/// leaves the point exactly one stretch, so their union is exactly where the time stage lets it lie. Pinning the point
/// at an instant t makes the most a node `b` lies after a node `a` in a solution the least of what it was, the most `a`
/// lies before instant 0 plus t plus the most `b` lies after the point, and the most the point lies after `a` less t
/// plus the most `b` lies after instant 0. The `travel` check compares such distances between the nodes of stays,
/// stages and explained moves with 0 and with the least travel of routes, so its outcome changes only at an instant
/// where one of those two terms meets one of those thresholds, or where a solution starts or stops leaving the point a
/// place. At each such instant, and over each stretch between two of them, the outcome is one, so the check is run
/// once on each, with the point held there.
///
/// Beyond differences the solver's bounds are sound but may be looser than the placements, so the point's range over
/// the solutions is only an outer bound of where it can lie, and it starts undecided. An interval of it is decided by
/// witnesses: the point is held within it and a placement meeting every constraint is searched for. None left drops
/// the interval. A placement on whole instants is a witness: every node an alignment, step or link reads is held where
/// it lies, which turns each such atom into one that holds or fails, so what is left is differences, and the exact
/// method above finds the instants of the point under them, each of which has a history. An interval the search
/// leaves unproved is halved, until `searchLimit` searches are spent; what is left then is undecided. A side the outer
/// bound leaves unbounded is not halved: it may hold infinitely many stretches, which this method does not tell apart.
struct FitReader {
    // MARK: - Property
    /// Searches with the point held within an interval that decide the instants of a network beyond differences.
    static let searchLimit = 64
    
    private let stage: TimeStage
    private let point: TimePoint
    private let searchLimit: Int
    
    /// The reference calendar, in which stretches are written.
    var reference: CalendarGrid? {
        stage.reference
    }
    
    // MARK: - Initializer
    init(
        canon: Canon,
        point: TimePoint,
        visitLimit: Int = TimeNetwork.visitLimit,
        searchLimit: Int = FitReader.searchLimit
    ) {
        self.stage = TimeStage(canon: canon, visitLimit: visitLimit, released: point)
        self.point = point
        self.searchLimit = searchLimit
    }
    
    // MARK: - Public
    /// The stretches within `window`, as instants after instant 0 of the reference calendar.
    func answer(within window: DistanceRange) -> FitAnswer {
        // No record places the point, so nothing but the checks holds it.
        guard let node = stage.node(of: point) else {
            return FitAnswer(stretches: [], undecided: cells(of: window).map { [written($0)] } ?? [])
        }
        
        let network = stage.network()
        let isPlain = stage.constraints.allSatisfy { constraint in
            constraint.alternatives.allSatisfy { atoms in atoms.allSatisfy(isDifference) }
        }
        if isPlain, let answer = exact(node, in: network, within: window) {
            return answer
        }
        
        // Where the search is cut or finds too many, the network under the constraints of one alternative stands for
        // the solutions, and dropping a choice only loosens it.
        let outer = network.solutions().compactMap { clipped($0.distance(from: 0, to: node), to: window) }
        
        return witnessed(node, in: network, outer: merged(outer), within: window)
    }
    
    // MARK: - Private
    /// The stretches of a network of differences alone, and the pieces whose search is cut, undecided; `nil` where its
    /// search is cut or finds too many, or a cut leaves `Int`'s range.
    private func exact(_ node: Int, in network: TimeNetwork, within window: DistanceRange) -> FitAnswer? {
        guard let solutions = network.exhaustiveSolutions() else { return nil }
        // Every tightening holds in every placement, so a search that visits every choice and finds none proves none.
        guard !solutions.isEmpty else { return FitAnswer(stretches: []) }
        
        let ranges = solutions.map { $0.distance(from: 0, to: node) }
        let feasible = merged(ranges.compactMap { clipped($0, to: window) })
        guard !feasible.isEmpty else { return FitAnswer(stretches: []) }
        guard let cuts = cuts(of: node, in: solutions, window: window) else { return nil }
        
        var stretches: [DistanceRange] = []
        var undecided: [DistanceRange] = []
        for interval in feasible {
            var run: DistanceRange?
            for piece in pieces(of: interval, at: cuts) {
                let isFit = isFit(node, in: piece, network: network)
                if isFit == true {
                    run = run.map { DistanceRange(least: $0.least, most: piece.most) } ?? piece
                    continue
                }
                
                if let current = run {
                    stretches.append(current)
                    run = nil
                }
                if isFit == nil {
                    undecided.append(piece)
                }
            }
            if let run {
                stretches.append(run)
            }
        }
        
        return FitAnswer(stretches: stretches, undecided: merged(undecided))
    }
    
    /// The instants of the outer bound decided by witnesses within `searchLimit` searches. Intervals are kept as cells,
    /// each bound held.
    private func witnessed(
        _ node: Int,
        in network: TimeNetwork,
        outer: [DistanceRange],
        within window: DistanceRange
    ) -> FitAnswer {
        var open = outer.compactMap(cells)
        var undecided: [DistanceRange] = []
        var sure: [DistanceRange] = []
        var searches = 0
        while !open.isEmpty, searches < searchLimit {
            let interval = open.removeFirst()
            searches += 1
            let search = network.adding([TimeConstraint(bounds(holding: node, within: written(interval)))]).witness()
            // No history puts the point within the interval.
            guard search.outcome != .empty else { continue }
            
            let found = search.placement.map { sureStretches(of: node, by: $0, in: network, within: window) } ?? []
            sure = joined(sure + found)
            open = open.flatMap { subtracting(found, from: $0) }
            undecided = undecided.flatMap { subtracting(found, from: $0) }
            let rest = subtracting(found, from: interval)
            guard rest == [interval] else {
                // A side left unbounded may hold infinitely many stretches, so only bounded rests are searched again.
                open += rest.filter(isBounded)
                undecided += rest.filter { !isBounded($0) }
                continue
            }
            
            if let halves = halves(of: interval) {
                open += halves
            } else {
                undecided.append(interval)
            }
        }
        
        return FitAnswer(stretches: sure.map(written), undecided: joined(open + undecided).map(written))
    }
    
    /// The instants a witness proves the point can lie at, as cells: under the network with every node an
    /// atom beyond differences reads held where the placement puts it, or failing that every node but the point.
    private func sureStretches(
        of node: Int,
        by placement: Placement,
        in network: TimeNetwork,
        within window: DistanceRange
    ) -> [DistanceRange] {
        guard placement.isWhole else { return [] }
        
        let constraints = stage.constraints
        let rounded = constraints.flatMap { constraint in
            constraint.alternatives.flatMap { atoms in atoms.filter { !isDifference($0) }.flatMap(\.nodes) }
        }
        let nodes = Set(rounded).subtracting([0, node])
        let every = Set(1..<max(network.nodeCount, 1)).subtracting([node])
        // Holding no node leaves the network as it is, whose search was already cut.
        for held in nodes.isEmpty || nodes == every ? [every] : [nodes, every] {
            guard
                let pinned = pinned(constraints, holding: held, except: node, by: placement, count: network.nodeCount),
                let answer = exact(node, in: pinned, within: window)
            else {
                continue
            }
            
            return joined(answer.stretches.compactMap(cells))
        }
        
        return []
    }
    
    /// The network of the constraints with each of `held` held where the placement puts it, each atom beyond
    /// differences that then reads no free node met or failed by the placement, and a link whose free node is the point
    /// alone and appears once turned into bounds on it. Where another atom beyond differences reads the point, the
    /// point is held too. `nil` where the placement puts a node between two instants or a number leaves `Int`'s range.
    private func pinned(
        _ constraints: [TimeConstraint],
        holding nodes: Set<Int>,
        except node: Int,
        by placement: Placement,
        count: Int
    ) -> TimeNetwork? {
        for held in [nodes, nodes.union([node])] {
            var kept: [TimeConstraint] = []
            for constraint in constraints {
                let alternatives = constraint.alternatives.map { atoms in
                    atoms.map { stated($0, holding: held, free: node, by: placement) }
                }
                guard alternatives.allSatisfy({ $0.allSatisfy { $0 != nil } }) else { break }
                
                kept.append(TimeConstraint(alternatives: alternatives.map { $0.flatMap { $0 ?? [] } }))
            }
            guard kept.count == constraints.count else { continue }
            
            var pins: [TimeAtom] = []
            for pinned in held.sorted() {
                guard let instant = placement.instant(of: pinned), instant != Int.min else { return nil }
                
                pins += bounds(holding: pinned, within: DistanceRange(least: Bound(instant), most: Bound(instant)))
            }
            
            return TimeNetwork(nodeCount: count, constraints: kept + [TimeConstraint(pins)])
        }
        
        return nil
    }
    
    /// The atom as differences with `held` held where the placement puts them: none where it holds, `never` where it
    /// fails, bounds on `free` for a link that reads it once; `nil` where it reads `free` otherwise.
    private func stated(
        _ atom: TimeAtom,
        holding held: Set<Int>,
        free node: Int,
        by placement: Placement
    ) -> [TimeAtom]? {
        if case .difference = atom {
            return [atom]
        }
        
        let free = atom.nodes.filter { $0 != 0 && !held.contains($0) }
        guard !free.isEmpty else { return placement.meets(atom) ? [] : [.never] }
        guard free.allSatisfy({ $0 == node }), case let .link(link) = atom else { return nil }
        
        return bounds(on: node, of: link, by: placement)
    }
    
    /// The link as bounds on `node` with the other nodes it reads where the placement puts them; `nil` where `node` is
    /// read with a weight of more than one or a number leaves `Int`'s range.
    private func bounds(on node: Int, of link: DifferenceLink, by placement: Placement) -> [TimeAtom]? {
        // How far `to` lies after `from` less how far `baseTo` lies after `baseFrom`, as weights on each node.
        let terms = [(link.to, 1), (link.from, -1), (link.baseTo, -1), (link.baseFrom, 1)]
        let weight = terms.filter { $0.0 == node }.reduce(0) { $0 + $1.1 }
        guard weight != 0 else { return placement.meets(.link(link)) ? [] : [.never] }
        guard abs(weight) == 1 else { return nil }
        
        var rest = 0
        for (other, sign) in terms where other != node {
            guard
                let instant = placement.instant(of: other),
                let term = sign == 1 ? instant : try? instant.negated(),
                let sum = try? rest.adding(term)
            else {
                return nil
            }
            
            rest = sum
        }
        // The distance is `weight * point + rest`, so where `weight` is 1 the point lies at most the range's most less
        // `rest` after instant 0, and at least its least less `rest`; where it is -1 the two bounds trade places.
        let after = weight == 1 ? (from: 0, to: node) : (from: node, to: 0)
        let before = weight == 1 ? (from: node, to: 0) : (from: 0, to: node)
        var atoms: [TimeAtom] = []
        if let most = link.range.most {
            guard let value = try? most.value.subtracting(rest) else { return nil }
            
            atoms.append(.difference(from: after.from, to: after.to, most: Bound(value, isStrict: most.isStrict)))
        }
        if let least = link.range.least {
            guard let value = try? rest.subtracting(least.value) else { return nil }
            
            atoms.append(.difference(from: before.from, to: before.to, most: Bound(value, isStrict: least.isStrict)))
        }
        
        return atoms
    }
    
    /// The point held within an interval by two differences.
    private func bounds(holding node: Int, within interval: DistanceRange) -> [TimeAtom] {
        var atoms: [TimeAtom] = []
        if let most = interval.most {
            atoms.append(.difference(from: 0, to: node, most: most))
        }
        if let least = interval.least, let value = try? least.value.negated() {
            atoms.append(.difference(from: node, to: 0, most: Bound(value, isStrict: least.isStrict)))
        }
        
        return atoms
    }
    
    /// The instants at which the outcome of the checks may change, in ascending order; `nil` where one leaves `Int`'s
    /// range.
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
    
    /// The nodes the `travel` check reads: each stay's ends, the ends of a place's lasting stays and the truth nodes of
    /// whether they end, each explained move's start and each stage's start and stop in every branch.
    private func checkedNodes(of history: History) -> Set<Int> {
        var nodes = Set(history.stays.lastingNodes)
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
    
    /// The interval cut at each of `cuts` inside it: each cut alone, and each stretch between two, in time order.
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
    
    /// Whether the world passes the time and checks stages with the point held within `piece`; `nil` where the
    /// search for its solutions is cut or finds too many.
    private func isFit(_ node: Int, in piece: DistanceRange, network: TimeNetwork) -> Bool? {
        guard piece.least.map({ (try? $0.value.negated()) != nil }) ?? true else { return nil }
        
        let held = network.adding([TimeConstraint(bounds(holding: node, within: piece))])
        guard let solutions = held.exhaustiveSolutions() else { return nil }
        guard !solutions.isEmpty else { return false }
        
        return TravelCheck(history: stage.history(of: solutions)).reasons().isEmpty
    }
    
    /// The ranges joined where they overlap or meet at an instant one of them holds, in time order.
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
    
    /// The instants the range and the window both hold; `nil` where none.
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
    
    /// Whether a least bound allows instants another does not: a lower value, or the same one held.
    private func isLooserLeast(_ bound: Bound, than other: Bound) -> Bool {
        bound.value < other.value || bound.value == other.value && !bound.isStrict && other.isStrict
    }
    
    /// Whether the later range starts no later than the earlier ends, with no instant between them that neither holds.
    private func isTouching(_ earlier: DistanceRange, _ later: DistanceRange) -> Bool {
        guard let most = earlier.most, let least = later.least else { return true }
        
        return least.value < most.value || least.value == most.value && !(least.isStrict && most.isStrict)
    }
    
    /// The instants strictly between the two, unbounded on a side that is `nil`.
    private func between(_ start: Int?, _ end: Int?) -> DistanceRange {
        DistanceRange(least: start.map { Bound($0, isStrict: true) }, most: end.map { Bound($0, isStrict: true) })
    }
    
    private func instant(_ value: Int) -> DistanceRange {
        DistanceRange(least: Bound(value), most: Bound(value))
    }
    
    /// A bound's value, `nil` where it is unbounded or held at the least value, as no instant lies there.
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
    
    /// The cells of a range whose ends are whole instants, with both bounds held; `nil` where it holds none. Cell `2t`
    /// is the instant `t` and cell `2t + 1` the instants strictly between `t` and `t + 1`, so a set of instants bounded
    /// by whole instants is a set of cells, and whole intervals of cells are intervals of instants.
    private func cells(of range: DistanceRange) -> DistanceRange? {
        var least: Bound?
        var most: Bound?
        do throws(TimeOverflow) {
            least = try range.least.map { bound throws(TimeOverflow) in
                Bound(try bound.value.multiplied(by: 2).adding(bound.isStrict ? 1 : 0))
            }
            most = try range.most.map { bound throws(TimeOverflow) in
                Bound(try bound.value.multiplied(by: 2).subtracting(bound.isStrict ? 1 : 0))
            }
        } catch {
            return nil
        }
        if let least, let most, least.value > most.value {
            return nil
        }
        
        return DistanceRange(least: least, most: most)
    }
    
    /// An interval of cells as the instants it holds: from an instant held, or after it where the first cell lies
    /// between two, to an instant held, or before it where the last cell lies between two.
    private func written(_ interval: DistanceRange) -> DistanceRange {
        let least = interval.least.map { bound in
            Bound(bound.value >> 1, isStrict: bound.value & 1 == 1)
        }
        let most = interval.most.map { bound in
            Bound((bound.value >> 1) + (bound.value & 1), isStrict: bound.value & 1 == 1)
        }
        
        return DistanceRange(least: least, most: most)
    }
    
    /// Intervals of cells joined where they overlap or are next to each other, in time order.
    private func joined(_ intervals: [DistanceRange]) -> [DistanceRange] {
        merged(intervals.map(written)).compactMap(cells)
    }
    
    /// The cells of an interval no interval of `cuts` holds, as intervals of cells in time order.
    private func subtracting(_ cuts: [DistanceRange], from interval: DistanceRange) -> [DistanceRange] {
        var rest = [interval]
        for cut in cuts {
            rest = rest.flatMap { piece -> [DistanceRange] in
                let isBefore = cut.most.flatMap { most in piece.least.map { most.value < $0.value } } ?? false
                let isAfter = cut.least.flatMap { least in piece.most.map { least.value > $0.value } } ?? false
                guard !isBefore, !isAfter else { return [piece] }
                
                // A side past `Int`'s end holds no instant.
                var left: [DistanceRange] = []
                if
                    let least = cut.least,
                    piece.least.map({ $0.value < least.value }) ?? true,
                    let end = try? least.value.subtracting(1)
                {
                    left.append(DistanceRange(least: piece.least, most: Bound(end)))
                }
                if
                    let most = cut.most,
                    piece.most.map({ most.value < $0.value }) ?? true,
                    let start = try? most.value.adding(1)
                {
                    left.append(DistanceRange(least: Bound(start), most: piece.most))
                }
                
                return left
            }
        }
        
        return rest
    }
    
    /// The two halves of an interval of cells bounded on both sides, split at a cell between its ends; `nil` where it
    /// is one cell or unbounded.
    private func halves(of interval: DistanceRange) -> [DistanceRange]? {
        guard let least = interval.least?.value, let most = interval.most?.value, least < most else { return nil }
        
        let middle = least / 2 + most / 2 + (least % 2 + most % 2) / 2
        let end = min(max(middle, least), most - 1)
        
        return [
            DistanceRange(least: Bound(least), most: Bound(end)),
            DistanceRange(least: Bound(end + 1), most: Bound(most))
        ]
    }
    
    private func isBounded(_ interval: DistanceRange) -> Bool {
        interval.least != nil && interval.most != nil
    }
}
