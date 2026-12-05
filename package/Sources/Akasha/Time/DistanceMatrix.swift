//
//  DistanceMatrix.swift
//  Akasha
//

// The tightest bound between every two nodes that a set of bounds gives over every path, so that every placement
// within them is one of the set's (a simple temporal network, minimal). A path whose bound falls below `Int`'s range
// is held at its least value, strict, which no placement of two points within world time crosses.
struct DistanceMatrix {
    // MARK: - Property
    let count: Int
    // `bounds[from][to]` is the most `to` lies after `from`, `nil` where unbounded.
    private var bounds: [[Bound?]]
    
    // MARK: - Initializer
    init(count: Int) {
        self.count = count
        self.bounds = (0..<count).map { row in (0..<count).map { $0 == row ? Bound(0) : nil } }
    }
    
    // MARK: - Public
    func most(from: Int, to: Int) -> Bound? {
        bounds[from][to]
    }
    
    // The distance `to` lies after `from`, as a range.
    func distance(from: Int, to: Int) -> DistanceRange {
        let least = bounds[to][from].flatMap { bound in
            bound.value == Int.min ? nil : Bound(-bound.value, isStrict: bound.isStrict)
        }
        
        return DistanceRange(least: least, most: bounds[from][to])
    }
    
    // Whether bounding `to` to lie at most `bound` after `from` leaves a placement: whether the cycle of the bound and
    // the most `from` lies after `to` is satisfiable, as `tighten(from:to:_:)` finds.
    func allows(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let back = bounds[to][from], let cycle = sum(bound, back) else { return true }
        
        return cycle.isSatisfiable
    }
    
    // Whether every placement within the bounds already lies within `bound`, so that tightening by it changes nothing.
    func entails(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let most = bounds[from][to] else { return false }
        
        return !bound.isTighter(than: most)
    }
    
    // Bounds `to` to lie at most `bound` after `from`, and closes every path through it.
    mutating func tighten(from: Int, to: Int, _ bound: Bound) -> Tightening {
        guard bound.isTighter(than: bounds[from][to]) else { return .unchanged }
        
        for first in 0..<count {
            guard let head = bounds[first][from], let through = sum(head, bound) else { continue }
            
            for last in 0..<count {
                guard let tail = bounds[to][last], let path = sum(through, tail) else { continue }
                
                if path.isTighter(than: bounds[first][last]) {
                    bounds[first][last] = path
                }
            }
        }
        guard bounds[from][from]?.isSatisfiable ?? true else { return .emptied }
        
        return .tightened
    }
    
    // The same bounds with `added` nodes more, each bounded from no other.
    func grown(by added: Int) -> DistanceMatrix {
        guard added > 0 else { return self }
        
        var matrix = DistanceMatrix(count: count + added)
        for row in 0..<count {
            matrix.bounds[row].replaceSubrange(0..<count, with: bounds[row])
        }
        
        return matrix
    }
    
    // MARK: - Private
    // The bound over two steps: `nil` past `Int`'s range above, as no bound, and held at its least below it.
    private func sum(_ first: Bound, _ second: Bound) -> Bound? {
        let result = first.value.addingReportingOverflow(second.value)
        guard result.overflow else { return Bound(result.partialValue, isStrict: first.isStrict || second.isStrict) }
        
        return first.value < 0 ? Bound(Int.min, isStrict: true) : nil
    }
}
