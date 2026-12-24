//
//  DistanceMatrix.swift
//  Akasha
//

import Synchronization

/// The tightest bound between every two nodes that a set of bounds gives over every path (a minimal simple temporal
/// network), so a new bound closes only the rows and columns it shortens. Changes can be recorded and undone, so a
/// search can settle branches onto one matrix instead of a copy for each.
struct DistanceMatrix: DistanceBounds, Hashable {
    // MARK: - Property
    private static let unbounded: UInt8 = 0
    private static let bounded: UInt8 = 1
    private static let strict: UInt8 = 2
    /// Added to a bounded kind whose value lies past `Int`'s range, held in `wideValues`.
    private static let wide: UInt8 = 4
    /// The storage of the matrix last released, whose pages are in memory already, for the next owned copy to fill.
    private static let released = Mutex<(values: [Int], kinds: [UInt8])?>(nil)
    
    private(set) var count: Int
    /// At `from * count + to`, the value of the most `to` lies after `from`, where `kinds` holds it bounded and not
    /// wide.
    private var values: [Int]
    /// By the index of a cell `kinds` holds wide, the value of its bound.
    private var wideValues: [Int: BigInteger]
    /// At `from * count + to`, whether `to` is bounded after `from`, and whether strictly: with `values`, near half the
    /// size of an optional bound.
    private var kinds: [UInt8]
    /// By the index of a cell, the branches its bound was derived from since recording began; empty where changes are
    /// not recorded.
    private var levels: [DecisionLevels]
    /// Each cell changed while recording, with its bound before and the branches that one was derived from; `nil` where
    /// changes are not recorded.
    private var changes: [(index: Int, bound: Bound?, levels: DecisionLevels)]?
    
    /// The point `undo(to:)` returns to.
    var mark: Int {
        changes?.count ?? 0
    }
    
    /// Each bound between two nodes as a difference.
    var differences: [TimeAtom] {
        (0..<count).flatMap { from in
            (0..<count).compactMap { to in
                guard from != to else { return nil }
                
                return most(from: from, to: to).map { .difference(from: from, to: to, most: $0) }
            }
        }
    }
    
    /// The same bounds, with no changes recorded.
    var unrecorded: DistanceMatrix {
        var matrix = self
        matrix.changes = nil
        matrix.levels = []
        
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
        self.wideValues = [:]
        self.kinds = kinds
        self.levels = []
        self.changes = nil
    }
    
    /// The bounds of networks that share node 0 alone, joined into one of `count` nodes, each part's node at its number
    /// there the node `nodes` gives: a path from a node of one part to a node of another passes node 0, so the most the
    /// one lies before the other is the most it lies before node 0 and the other after it.
    init(count: Int, joining parts: [(matrix: DistanceMatrix, nodes: [Int])]) {
        self.init(count: count)
        for (index, part) in parts.enumerated() {
            for (from, row) in part.nodes.enumerated() {
                for (to, column) in part.nodes.enumerated() {
                    store(part.matrix.most(from: from, to: to), at: row * count + column)
                }
                guard row != 0, let head = part.matrix.most(from: from, to: 0) else { continue }
                
                for (other, joined) in parts.enumerated() where other != index {
                    for (to, column) in joined.nodes.enumerated() where column != 0 {
                        guard let tail = joined.matrix.most(from: 0, to: to) else { continue }
                        
                        store(head.adding(tail), at: row * count + column)
                    }
                }
            }
        }
    }
    
    // MARK: - Public
    /// Whether both hold the same bounds, whatever changes either records.
    static func == (matrix: DistanceMatrix, other: DistanceMatrix) -> Bool {
        matrix.count == other.count && matrix.values == other.values && matrix.kinds == other.kinds
            && matrix.wideValues == other.wideValues
    }
    
    func hash(into hasher: inout Hasher) {
        values.withUnsafeBytes { hasher.combine(bytes: $0) }
    }
    
    func most(from: Int, to: Int) -> Bound? {
        cell(at: from * count + to)
    }
    
    /// Whether the most `to` lies after `from` is bounded.
    func isBounded(from: Int, to: Int) -> Bool {
        kinds[from * count + to] != DistanceMatrix.unbounded
    }
    
    /// The branches the most `to` lies after `from` was derived from since recording began.
    func levels(from: Int, to: Int) -> DecisionLevels {
        levels(at: from * count + to)
    }
    
    /// The index of the cell holding the most `to` lies after `from`, as `changedIndices(since:)` gives it.
    func cellIndex(from: Int, to: Int) -> Int {
        from * count + to
    }
    
    /// The index of the cell of each change recorded past the first `changed`, oldest first, a cell once for each
    /// change; `nil` where changes are not recorded, or fewer than `changed` are.
    func changedIndices(since changed: Int) -> [Int]? {
        guard let changes, changed <= changes.count else { return nil }
        
        return changes[changed...].map(\.index)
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
    
    /// The bounds between every two of `nodes`, each numbered by its place there, recording none: the bounds are
    /// closed, so these hold every path between those nodes.
    func projected(onto nodes: [Int]) -> DistanceMatrix {
        var matrix = DistanceMatrix(count: nodes.count)
        for (row, from) in nodes.enumerated() {
            for (column, to) in nodes.enumerated() {
                let (index, source) = (row * nodes.count + column, from * count + to)
                matrix.values[index] = values[source]
                matrix.kinds[index] = kinds[source]
                if kinds[source] & DistanceMatrix.wide != 0 {
                    matrix.wideValues[index] = wideValues[source]
                }
            }
        }
        
        return matrix
    }
    
    /// The bounds between every two nodes of one of `groups`, which are apart, and none between two of two, recording
    /// none.
    func separated(into groups: [[Int]]) -> DistanceMatrix {
        var matrix = DistanceMatrix(count: count)
        for group in groups {
            for from in group {
                for to in group {
                    matrix.store(cell(at: from * count + to), at: from * count + to)
                }
            }
        }
        
        return matrix
    }
    
    /// The border that adds `nodes` to the bounds projected onto `core`, each node numbered by its place there and
    /// those of `core` first.
    func border(of nodes: [Int], around core: [Int]) -> MatrixBorder {
        let held = core + nodes
        var values: [Int] = []
        var kinds: [UInt8] = []
        var wideValues: [Int: BigInteger] = [:]
        values.reserveCapacity(held.count * held.count - core.count * core.count)
        kinds.reserveCapacity(held.count * held.count - core.count * core.count)
        for (row, from) in held.enumerated() {
            for to in held[(row < core.count ? core.count : 0)...] {
                let source = from * count + to
                if self.kinds[source] & DistanceMatrix.wide != 0 {
                    wideValues[values.count] = self.wideValues[source]
                }
                values.append(self.values[source])
                kinds.append(self.kinds[source])
            }
        }
        
        return MatrixBorder(count: nodes.count, values: values, kinds: kinds, wideValues: wideValues)
    }
    
    /// The same bounds with the nodes of `border` more, recording none.
    func bordered(by border: MatrixBorder) -> DistanceMatrix {
        var matrix = owned(growingBy: border.count)
        var position = 0
        for row in 0..<matrix.count {
            for column in (row < count ? count : 0)..<matrix.count {
                let index = row * matrix.count + column
                matrix.values[index] = border.values[position]
                matrix.kinds[index] = border.kinds[position]
                if border.kinds[position] & DistanceMatrix.wide != 0 {
                    matrix.wideValues[index] = border.wideValues[position]
                }
                position += 1
            }
        }
        
        return matrix
    }
    
    /// The same bounds with `changes` made, recording none.
    func applying(_ changes: MatrixChanges) -> DistanceMatrix {
        var matrix = unrecorded
        for (index, bound) in zip(changes.indices, changes.bounds) {
            matrix.store(bound, at: index)
        }
        
        return matrix
    }
    
    /// Bounds `to` to lie at most `bound`, derived from the branches at `levels`, after `from`, and closes every path
    /// through it. Where it is emptied, the bound from `from` to itself is derived from the branches that emptied it.
    mutating func tighten(
        from: Int,
        to: Int,
        _ bound: Bound,
        derivedFrom levels: DecisionLevels = .none
    ) -> Tightening {
        guard bound.isTighter(than: cell(at: from * count + to)) else { return .unchanged }
        
        close(from: from, to: to, bound, levels)
        guard cell(at: from * count + from)?.isSatisfiable ?? true else { return .emptied }
        
        return .tightened
    }
    
    /// Records each change from here on, so that `undo(to:)` can take it back.
    mutating func record() {
        guard changes == nil else { return }
        
        changes = []
        levels = [DecisionLevels](repeating: .none, count: count * count)
    }
    
    /// Takes back every change recorded since `mark`.
    mutating func undo(to mark: Int) {
        guard var changes else { return }
        
        while changes.count > mark {
            let change = changes.removeLast()
            store(change.bound, at: change.index)
            levels[change.index] = change.levels
        }
        self.changes = changes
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
        matrix.wideValues = Dictionary(uniqueKeysWithValues: wideValues.map { index, value in
            (key: index / count * grown + index % count, value: value)
        })
        matrix.count = grown
        matrix.levels = []
        matrix.changes = nil
        
        return matrix
    }
    
    /// Gives up the storage for the next owned copy to fill, leaving the matrix with none.
    mutating func release() {
        let storage = (values: values, kinds: kinds)
        values = []
        wideValues = [:]
        kinds = []
        count = 0
        levels = []
        changes = nil
        DistanceMatrix.released.withLock { $0 = storage }
    }
    
    // MARK: - Private
    /// Closes every path through the new bound over the rows and columns it shortens.
    private mutating func close(from: Int, to: Int, _ bound: Bound, _ levels: DecisionLevels) {
        if
            wideValues.isEmpty,
            let value = bound.value.intValue,
            closeNarrowly(from: from, to: to, value, bound.isStrict, levels)
        {
            return
        }
        
        var rows: [(row: Int, through: Bound, levels: DecisionLevels)] = []
        var columns: [(column: Int, tail: Bound, levels: DecisionLevels)] = []
        for node in 0..<count {
            if let head = cell(at: node * count + from) {
                let through = head.adding(bound)
                if through.isTighter(than: cell(at: node * count + to)) {
                    let head = self.levels(at: node * count + from)
                    rows.append((row: node, through: through, levels: head.union(levels)))
                }
            }
            if let tail = cell(at: to * count + node) {
                let reach = bound.adding(tail)
                if reach.isTighter(than: cell(at: from * count + node)) {
                    columns.append((column: node, tail: tail, levels: self.levels(at: to * count + node)))
                }
            }
        }
        for row in rows {
            for column in columns {
                let index = row.row * count + column.column
                set(index, to: row.through.adding(column.tail), row.levels.union(column.levels))
            }
        }
    }
    
    /// `close(from:to:_:)` in `Int` where every value is held in `values`: `false`, changing nothing, where a path
    /// through the bound leaves `Int`'s range before any cell is set. A sum of a row and a column that leaves it is set
    /// exactly.
    private mutating func closeNarrowly(
        from: Int,
        to: Int,
        _ value: Int,
        _ isStrict: Bool,
        _ levels: DecisionLevels
    ) -> Bool {
        var rows: [(row: Int, through: Int, isStrict: Bool, levels: DecisionLevels)] = []
        var columns: [(column: Int, tail: Int, isStrict: Bool, levels: DecisionLevels)] = []
        for node in 0..<count {
            let headKind = kinds[node * count + from]
            if headKind != DistanceMatrix.unbounded {
                let (through, isOverflow) = values[node * count + from].addingReportingOverflow(value)
                guard !isOverflow else { return false }
                
                let isThroughStrict = isStrict || headKind == DistanceMatrix.strict
                if isTighter(through, isThroughStrict, thanCellAt: node * count + to) {
                    let head = self.levels(at: node * count + from).union(levels)
                    rows.append((row: node, through: through, isStrict: isThroughStrict, levels: head))
                }
            }
            let tailKind = kinds[to * count + node]
            if tailKind != DistanceMatrix.unbounded {
                let tail = values[to * count + node]
                let (reach, isOverflow) = value.addingReportingOverflow(tail)
                guard !isOverflow else { return false }
                
                let isTailStrict = tailKind == DistanceMatrix.strict
                if isTighter(reach, isStrict || isTailStrict, thanCellAt: from * count + node) {
                    let levels = self.levels(at: to * count + node)
                    columns.append((column: node, tail: tail, isStrict: isTailStrict, levels: levels))
                }
            }
        }
        for row in rows {
            for column in columns {
                let index = row.row * count + column.column
                let isPathStrict = row.isStrict || column.isStrict
                let (path, isOverflow) = row.through.addingReportingOverflow(column.tail)
                guard !isOverflow else {
                    let path = Bound(BigInteger(row.through) + BigInteger(column.tail), isStrict: isPathStrict)
                    set(index, to: path, row.levels.union(column.levels))
                    continue
                }
                guard isTighter(path, isPathStrict, thanCellAt: index) else { continue }
                
                if changes != nil {
                    let before = cell(at: index)
                    changes?.append((index: index, bound: before, levels: self.levels[index]))
                    self.levels[index] = row.levels.union(column.levels)
                }
                kinds[index] = isPathStrict ? DistanceMatrix.strict : DistanceMatrix.bounded
                values[index] = path
            }
        }
        
        return true
    }
    
    /// Whether a bound of `value` is tighter than the cell's, which `values` holds.
    private func isTighter(_ value: Int, _ isStrict: Bool, thanCellAt index: Int) -> Bool {
        let kind = kinds[index]
        guard kind != DistanceMatrix.unbounded else { return true }
        
        let held = values[index]
        
        return value < held || value == held && isStrict && kind != DistanceMatrix.strict
    }
    
    /// Sets the cell to `bound`, derived from `levels`, where it is tighter, recording the change.
    private mutating func set(_ index: Int, to bound: Bound, _ levels: DecisionLevels) {
        let before = cell(at: index)
        guard bound.isTighter(than: before) else { return }
        
        if changes != nil {
            changes?.append((index: index, bound: before, levels: self.levels[index]))
            self.levels[index] = levels
        }
        store(bound, at: index)
    }
    
    private func levels(at index: Int) -> DecisionLevels {
        levels.isEmpty ? .none : levels[index]
    }
    
    private func cell(at index: Int) -> Bound? {
        let kind = kinds[index]
        guard kind != DistanceMatrix.unbounded else { return nil }
        
        let isStrict = kind & DistanceMatrix.strict != 0
        guard kind & DistanceMatrix.wide != 0, let value = wideValues[index] else {
            return Bound(BigInteger(values[index]), isStrict: isStrict)
        }
        
        return Bound(value, isStrict: isStrict)
    }
    
    private mutating func store(_ bound: Bound?, at index: Int) {
        if kinds[index] & DistanceMatrix.wide != 0 {
            wideValues[index] = nil
        }
        guard let bound else {
            kinds[index] = DistanceMatrix.unbounded
            values[index] = 0
            return
        }
        
        let kind = bound.isStrict ? DistanceMatrix.strict : DistanceMatrix.bounded
        guard let value = bound.value.intValue else {
            kinds[index] = kind | DistanceMatrix.wide
            values[index] = 0
            wideValues[index] = bound.value
            return
        }
        
        kinds[index] = kind
        values[index] = value
    }
}
