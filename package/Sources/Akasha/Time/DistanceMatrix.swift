//
//  DistanceMatrix.swift
//  Akasha
//

/// The tightest bound between every two nodes that a set of bounds gives over every path (a minimal simple temporal
/// network). A path whose bound falls below `Int`'s range is held at its least value, strict, which no placement of two
/// points within world time crosses. While every bound lies within `exactLimit` of zero, three bounds add up within
/// `Int`'s range, so a new bound closes only the rows and columns it shortens. Changes can be recorded and undone, so a
/// search can settle branches onto one matrix instead of a copy for each.
struct DistanceMatrix {
    // MARK: - Property
    private static let exactLimit = 1 << 60
    
    private(set) var count: Int
    /// `bounds[from * count + to]` is the most `to` lies after `from`, `nil` where unbounded.
    private var bounds: [Bound?]
    /// Whether every bound set lies within `exactLimit` of zero.
    private var isExact: Bool
    /// Each cell changed while recording, with its bound before; `nil` where changes are not recorded.
    private var changes: [(index: Int, bound: Bound?)]?
    
    /// The point `undo(to:)` returns to.
    var mark: (changed: Int, isExact: Bool) {
        (changed: changes?.count ?? 0, isExact: isExact)
    }
    
    /// The same bounds, with no changes recorded.
    var unrecorded: DistanceMatrix {
        var matrix = self
        matrix.changes = nil
        
        return matrix
    }
    
    // MARK: - Initializer
    init(count: Int) {
        var bounds = [Bound?](repeating: nil, count: count * count)
        for node in 0..<count {
            bounds[node * count + node] = Bound(0)
        }
        
        self.count = count
        self.bounds = bounds
        self.isExact = true
        self.changes = nil
    }
    
    // MARK: - Public
    func most(from: Int, to: Int) -> Bound? {
        bounds[from * count + to]
    }
    
    /// Whether it bounds the distance between every two of `nodes` as `other` does.
    func isBounding(_ nodes: [Int], as other: DistanceMatrix) -> Bool {
        nodes.allSatisfy { from in
            nodes.allSatisfy { to in most(from: from, to: to) == other.most(from: from, to: to) }
        }
    }
    
    /// The distance `to` lies after `from`, as a range.
    func distance(from: Int, to: Int) -> DistanceRange {
        let least = bounds[to * count + from].flatMap { bound in
            bound.value == Int.min ? nil : Bound(-bound.value, isStrict: bound.isStrict)
        }
        
        return DistanceRange(least: least, most: bounds[from * count + to])
    }
    
    /// Whether bounding `to` to lie at most `bound` after `from` leaves a placement: whether the cycle of the bound and
    /// the most `from` lies after `to` is satisfiable, as `tighten(from:to:_:)` finds.
    func allows(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let back = bounds[to * count + from], let cycle = DistanceMatrix.sum(bound, back) else { return true }
        
        return cycle.isSatisfiable
    }
    
    /// Whether bounding both differences, each `to` at most `most` after `from`, leaves a placement as far as the cycle
    /// through both shows: the cycle of the two bounds and the tightest paths joining the end of each to the start of
    /// the other is satisfiable. Where each is allowed alone, this is whether the second is allowed after tightening by
    /// the first.
    func allows(
        _ first: (from: Int, to: Int, most: Bound),
        and second: (from: Int, to: Int, most: Bound)
    ) -> Bool {
        guard
            let join = bounds[first.to * count + second.from],
            let back = bounds[second.to * count + first.from],
            let head = DistanceMatrix.sum(first.most, join),
            let through = DistanceMatrix.sum(head, second.most),
            let cycle = DistanceMatrix.sum(through, back)
        else {
            return true
        }
        
        return cycle.isSatisfiable
    }
    
    /// Whether every placement within the bounds already lies within `bound`, so that tightening by it changes nothing.
    func entails(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let most = bounds[from * count + to] else { return false }
        
        return !bound.isTighter(than: most)
    }
    
    // Bounds `to` to lie at most `bound` after `from`, and closes every path through it.
    mutating func tighten(from: Int, to: Int, _ bound: Bound) -> Tightening {
        guard bound.isTighter(than: bounds[from * count + to]) else { return .unchanged }
        
        if isExact, DistanceMatrix.isExact(bound) {
            closeExactly(from: from, to: to, bound)
        } else {
            isExact = false
            close(from: from, to: to, bound)
        }
        guard bounds[from * count + from]?.isSatisfiable ?? true else { return .emptied }
        
        return .tightened
    }
    
    // Records each change from here on, so that `undo(to:)` can take it back.
    mutating func record() {
        changes = changes ?? []
    }
    
    // Takes back every change recorded since `mark`.
    mutating func undo(to mark: (changed: Int, isExact: Bool)) {
        guard var changes else { return }
        
        while changes.count > mark.changed {
            let change = changes.removeLast()
            bounds[change.index] = change.bound
        }
        self.changes = changes
        isExact = mark.isExact
    }
    
    /// The same bounds with `added` nodes more, each bounded from no other.
    func grown(by added: Int) -> DistanceMatrix {
        guard added > 0 else { return self }
        
        let grown = count + added
        var matrix = self
        matrix.bounds = []
        matrix.bounds.reserveCapacity(grown * grown)
        for row in 0..<count {
            matrix.bounds.append(contentsOf: bounds[row * count..<(row + 1) * count])
            matrix.bounds.append(contentsOf: repeatElement(nil, count: added))
        }
        for row in count..<grown {
            matrix.bounds.append(contentsOf: repeatElement(nil, count: grown))
            matrix.bounds[row * grown + row] = Bound(0)
        }
        matrix.count = grown
        matrix.changes = nil
        
        return matrix
    }
    
    // MARK: - Private
    /// The bound over two steps: `nil` past `Int`'s range above, as no bound, and held at its least below it.
    private static func sum(_ first: Bound, _ second: Bound) -> Bound? {
        let result = first.value.addingReportingOverflow(second.value)
        guard result.overflow else { return Bound(result.partialValue, isStrict: first.isStrict || second.isStrict) }
        
        return first.value < 0 ? Bound(Int.min, isStrict: true) : nil
    }
    
    // Closes every path through the new bound, over every row and column.
    private mutating func close(from: Int, to: Int, _ bound: Bound) {
        for first in 0..<count {
            guard
                let head = bounds[first * count + from],
                let through = DistanceMatrix.sum(head, bound)
            else {
                continue
            }
            
            for last in 0..<count {
                guard
                    let tail = bounds[to * count + last],
                    let path = DistanceMatrix.sum(through, tail)
                else {
                    continue
                }
                
                set(first * count + last, to: path)
            }
        }
    }
    
    // Closes every path through the new bound over the rows and columns it shortens, as no sum leaves `Int`'s range.
    private mutating func closeExactly(from: Int, to: Int, _ bound: Bound) {
        var rows: [(row: Int, through: Bound)] = []
        var columns: [(column: Int, tail: Bound)] = []
        for node in 0..<count {
            if let head = bounds[node * count + from] {
                let through = Bound(head.value + bound.value, isStrict: head.isStrict || bound.isStrict)
                if through.isTighter(than: bounds[node * count + to]) {
                    rows.append((row: node, through: through))
                }
            }
            if let tail = bounds[to * count + node] {
                let reach = Bound(bound.value + tail.value, isStrict: bound.isStrict || tail.isStrict)
                if reach.isTighter(than: bounds[from * count + node]) {
                    columns.append((column: node, tail: tail))
                }
            }
        }
        for (row, through) in rows {
            for (column, tail) in columns {
                let path = Bound(through.value + tail.value, isStrict: through.isStrict || tail.isStrict)
                if set(row * count + column, to: path), !DistanceMatrix.isExact(path) {
                    isExact = false
                }
            }
        }
    }
    
    private static func isExact(_ bound: Bound) -> Bool {
        (-exactLimit...exactLimit).contains(bound.value)
    }
    
    // Sets the cell to `bound` where it is tighter, recording the change; `false` where it is not.
    @discardableResult
    private mutating func set(_ index: Int, to bound: Bound) -> Bool {
        guard bound.isTighter(than: bounds[index]) else { return false }
        
        changes?.append((index: index, bound: bounds[index]))
        bounds[index] = bound
        
        return true
    }
}
