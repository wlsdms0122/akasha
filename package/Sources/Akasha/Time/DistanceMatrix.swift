//
//  DistanceMatrix.swift
//  Akasha
//

import Synchronization

/// The tightest bound between every two nodes that a set of bounds gives over every path (a minimal simple temporal
/// network). A path whose bound falls below `Int`'s range is held at its least value, strict, which no placement of two
/// points within world time crosses. While every bound lies within `exactLimit` of zero, three bounds add up within
/// `Int`'s range, so a new bound closes only the rows and columns it shortens. Changes can be recorded and undone, so a
/// search can settle branches onto one matrix instead of a copy for each.
struct DistanceMatrix {
    // MARK: - Property
    private static let exactLimit = 1 << 60
    
    private static let unbounded: UInt8 = 0
    private static let bounded: UInt8 = 1
    private static let strict: UInt8 = 2
    /// The storage of the matrix last released, whose pages are in memory already, for the next owned copy to fill.
    private static let released = Mutex<(values: [Int], kinds: [UInt8])?>(nil)
    
    private(set) var count: Int
    /// At `from * count + to`, the value of the most `to` lies after `from`, where `kinds` holds it bounded.
    private var values: [Int]
    /// At `from * count + to`, whether `to` is bounded after `from`, and whether strictly: with `values`, near half the
    /// size of an optional bound.
    private var kinds: [UInt8]
    /// Whether every bound set lies within `exactLimit` of zero.
    private(set) var isExact: Bool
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
    
    /// The cells changed since recording began, each with its bound now; `nil` where changes are not recorded.
    var changedCells: MatrixChanges? {
        guard let changes else { return nil }
        
        let indices = Set(changes.map(\.index)).sorted()
        
        return MatrixChanges(indices: indices, bounds: indices.map(cell(at:)))
    }
    
    // MARK: - Initializer
    init(count: Int) {
        var kinds = [UInt8](repeating: DistanceMatrix.unbounded, count: count * count)
        for node in 0..<count {
            kinds[node * count + node] = DistanceMatrix.bounded
        }
        
        self.count = count
        self.values = [Int](repeating: 0, count: count * count)
        self.kinds = kinds
        self.isExact = true
        self.changes = nil
    }
    
    /// The bounds of networks that share node 0 alone, joined into one of `count` nodes, each part's node at its number
    /// there the node `nodes` gives: a path from a node of one part to a node of another passes node 0, so the most the
    /// one lies before the other is the most it lies before node 0 and the other after it.
    init(count: Int, joining parts: [(matrix: DistanceMatrix, nodes: [Int])]) {
        self.init(count: count)
        isExact = parts.allSatisfy(\.matrix.isExact)
        for (index, part) in parts.enumerated() {
            for (from, row) in part.nodes.enumerated() {
                for (to, column) in part.nodes.enumerated() {
                    store(part.matrix.most(from: from, to: to), at: row * count + column)
                }
                guard row != 0, let head = part.matrix.most(from: from, to: 0) else { continue }
                
                for (other, joined) in parts.enumerated() where other != index {
                    for (to, column) in joined.nodes.enumerated() where column != 0 {
                        guard let tail = joined.matrix.most(from: 0, to: to), let path = Self.sum(head, tail) else {
                            continue
                        }
                        
                        store(path, at: row * count + column)
                        isExact = isExact && Self.isExact(path)
                    }
                }
            }
        }
    }
    
    // MARK: - Public
    func most(from: Int, to: Int) -> Bound? {
        cell(at: from * count + to)
    }
    
    /// Whether it bounds the distance between every two of `nodes` as `other` does.
    func isBounding(_ nodes: [Int], as other: DistanceMatrix) -> Bool {
        nodes.allSatisfy { from in
            nodes.allSatisfy { to in most(from: from, to: to) == other.most(from: from, to: to) }
        }
    }
    
    /// Whether it bounds the distance between every two of `nodes`, in ascending order, as `start` with `changes` made
    /// does.
    func isBounding(_ nodes: [Int], as changes: MatrixChanges, over start: DistanceMatrix) -> Bool {
        var position = 0
        for from in nodes {
            for to in nodes {
                let index = from * count + to
                while position < changes.indices.count, changes.indices[position] < index {
                    position += 1
                }
                let isChanged = position < changes.indices.count && changes.indices[position] == index
                guard cell(at: index) == (isChanged ? changes.bounds[position] : start.cell(at: index)) else {
                    return false
                }
            }
        }
        
        return true
    }
    
    /// The same bounds with `changes` made, recording none.
    func applying(_ changes: MatrixChanges) -> DistanceMatrix {
        var matrix = unrecorded
        for (index, bound) in zip(changes.indices, changes.bounds) {
            matrix.store(bound, at: index)
            if let bound, !DistanceMatrix.isExact(bound) {
                matrix.isExact = false
            }
        }
        
        return matrix
    }
    
    /// The distance `to` lies after `from`, as a range.
    func distance(from: Int, to: Int) -> DistanceRange {
        let least = cell(at: to * count + from).flatMap { bound in
            bound.value == Int.min ? nil : Bound(-bound.value, isStrict: bound.isStrict)
        }
        
        return DistanceRange(least: least, most: cell(at: from * count + to))
    }
    
    /// Whether bounding `to` to lie at most `bound` after `from` leaves a placement: whether the cycle of the bound and
    /// the most `from` lies after `to` is satisfiable, as `tighten(from:to:_:)` finds.
    func allows(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let back = cell(at: to * count + from), let cycle = DistanceMatrix.sum(bound, back) else { return true }
        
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
            let join = cell(at: first.to * count + second.from),
            let back = cell(at: second.to * count + first.from),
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
        guard let most = cell(at: from * count + to) else { return false }
        
        return !bound.isTighter(than: most)
    }
    
    // Bounds `to` to lie at most `bound` after `from`, and closes every path through it.
    mutating func tighten(from: Int, to: Int, _ bound: Bound) -> Tightening {
        guard bound.isTighter(than: cell(at: from * count + to)) else { return .unchanged }
        
        if isExact, DistanceMatrix.isExact(bound) {
            closeExactly(from: from, to: to, bound)
        } else {
            isExact = false
            close(from: from, to: to, bound)
        }
        guard cell(at: from * count + from)?.isSatisfiable ?? true else { return .emptied }
        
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
            store(change.bound, at: change.index)
        }
        self.changes = changes
        isExact = mark.isExact
    }
    
    /// The same bounds with `added` nodes more, each bounded from no other.
    func grown(by added: Int) -> DistanceMatrix {
        guard added > 0 else { return self }
        
        return owned(growingBy: added)
    }
    
    /// The same bounds with `added` nodes more, each bounded from no other, in storage no other matrix shares: the
    /// storage last released where there is some.
    func owned(growingBy added: Int) -> DistanceMatrix {
        let grown = count + added
        var storage: (values: [Int], kinds: [UInt8]) = DistanceMatrix.released.withLock { released in
            defer { released = nil }
            
            return released
        } ?? (values: [], kinds: [])
        storage.values.removeAll(keepingCapacity: true)
        storage.values.reserveCapacity(grown * grown)
        storage.kinds.removeAll(keepingCapacity: true)
        storage.kinds.reserveCapacity(grown * grown)
        for row in 0..<count {
            storage.values.append(contentsOf: values[row * count..<(row + 1) * count])
            storage.values.append(contentsOf: repeatElement(0, count: added))
            storage.kinds.append(contentsOf: kinds[row * count..<(row + 1) * count])
            storage.kinds.append(contentsOf: repeatElement(DistanceMatrix.unbounded, count: added))
        }
        storage.values.append(contentsOf: repeatElement(0, count: added * grown))
        storage.kinds.append(contentsOf: repeatElement(DistanceMatrix.unbounded, count: added * grown))
        for row in count..<grown {
            storage.kinds[row * grown + row] = DistanceMatrix.bounded
        }
        
        var matrix = self
        matrix.values = storage.values
        matrix.kinds = storage.kinds
        matrix.count = grown
        matrix.changes = nil
        
        return matrix
    }
    
    // Gives up the storage for the next owned copy to fill, leaving the matrix with none.
    mutating func release() {
        let storage = (values: values, kinds: kinds)
        values = []
        kinds = []
        count = 0
        changes = nil
        DistanceMatrix.released.withLock { $0 = storage }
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
                let head = cell(at: first * count + from),
                let through = DistanceMatrix.sum(head, bound)
            else {
                continue
            }
            
            for last in 0..<count {
                guard
                    let tail = cell(at: to * count + last),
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
            if let head = cell(at: node * count + from) {
                let through = Bound(head.value + bound.value, isStrict: head.isStrict || bound.isStrict)
                if through.isTighter(than: cell(at: node * count + to)) {
                    rows.append((row: node, through: through))
                }
            }
            if let tail = cell(at: to * count + node) {
                let reach = Bound(bound.value + tail.value, isStrict: bound.isStrict || tail.isStrict)
                if reach.isTighter(than: cell(at: from * count + node)) {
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
        let before = cell(at: index)
        guard bound.isTighter(than: before) else { return false }
        
        changes?.append((index: index, bound: before))
        store(bound, at: index)
        
        return true
    }
    
    private func cell(at index: Int) -> Bound? {
        let kind = kinds[index]
        guard kind != DistanceMatrix.unbounded else { return nil }
        
        return Bound(values[index], isStrict: kind == DistanceMatrix.strict)
    }
    
    private mutating func store(_ bound: Bound?, at index: Int) {
        guard let bound else {
            kinds[index] = DistanceMatrix.unbounded
            values[index] = 0
            return
        }
        
        kinds[index] = bound.isStrict ? DistanceMatrix.strict : DistanceMatrix.bounded
        values[index] = bound.value
    }
}
