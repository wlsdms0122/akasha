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
    /// By the index of a cell, the branches its bound was derived from since recording began; empty until some bound is
    /// derived from one.
    private var levels: [DecisionLevels]
    /// Each cell changed while recording, with what `values`, `kinds` and `levels` held of it before; `nil` where
    /// changes are not recorded.
    private var changes: [(index: Int, value: Int, kind: UInt8, levels: DecisionLevels)]?
    /// What `wideValues` held of each cell changed that was wide before, in order.
    private var wideChanges: [BigInteger] = []
    
    /// The point `undo(to:)` returns to.
    var mark: Int {
        changes?.count ?? 0
    }
    
    /// Whether some bound was derived from a branch since recording began.
    var isDerivedFromBranches: Bool {
        !levels.isEmpty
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
        matrix.wideChanges = []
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
    
    /// Bounds each pair as `bounds` gives it, all before any path through them is closed: bounds that were closed are
    /// closed again over the paths through the pairs' nodes alone. Where it is emptied, the bound from one of those to
    /// itself is derived from the branches that emptied it.
    mutating func tighten(_ bounds: [(from: Int, to: Int, most: Bound, levels: DecisionLevels)]) -> Tightening {
        var ends: Set<Int> = []
        for (from, to, most, levels) in bounds where most.isTighter(than: cell(at: from * count + to)) {
            set(from * count + to, to: most, levels)
            ends.formUnion([from, to])
        }
        guard !ends.isEmpty else { return .unchanged }
        
        for node in ends.sorted() {
            close(through: node)
            guard cell(at: node * count + node)?.isSatisfiable ?? true else { return .emptied }
        }
        
        return .tightened
    }
    
    /// Records each change from here on, so that `undo(to:)` can take it back.
    mutating func record() {
        guard changes == nil else { return }
        
        changes = []
    }
    
    /// Takes back every change recorded since `mark`.
    mutating func undo(to mark: Int) {
        guard var recorded = changes, recorded.count > mark else { return }
        
        // Taken out, so that taking a change off copies none.
        changes = nil
        while recorded.count > mark {
            let change = recorded.removeLast()
            if kinds[change.index] & DistanceMatrix.wide != 0 {
                wideValues[change.index] = nil
            }
            if change.kind & DistanceMatrix.wide != 0 {
                wideValues[change.index] = wideChanges.removeLast()
            }
            values[change.index] = change.value
            kinds[change.index] = change.kind
            if !levels.isEmpty {
                levels[change.index] = change.levels
            }
        }
        changes = recorded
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
        matrix.wideChanges = []
        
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
        wideChanges = []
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
        
        var rows: [(row: Int, through: Bound)] = []
        var columns: [(column: Int, tail: Bound)] = []
        for node in 0..<count {
            if let head = cell(at: node * count + from) {
                let through = head.adding(bound)
                if through.isTighter(than: cell(at: node * count + to)) {
                    rows.append((row: node, through: through))
                }
            }
            if let tail = cell(at: to * count + node) {
                let reach = bound.adding(tail)
                if reach.isTighter(than: cell(at: from * count + node)) {
                    columns.append((column: node, tail: tail))
                }
            }
        }
        shorten(rows, columns, from: from, to: to, levels)
    }
    
    /// Closes every path from a node to another through `node`.
    private mutating func close(through node: Int) {
        let others = (0..<count).filter { $0 != node }
        guard wideValues.isEmpty else {
            let rows = others.compactMap { row in cell(at: row * count + node).map { (row: row, through: $0) } }
            let columns = others.compactMap { column in
                cell(at: node * count + column).map { (column: column, tail: $0) }
            }
            shorten(rows, columns, from: node, to: node, .none)
            
            return
        }
        
        let rows = others.filter { kinds[$0 * count + node] != DistanceMatrix.unbounded }.map { row in
            (
                row: row,
                through: values[row * count + node],
                isStrict: kinds[row * count + node] == DistanceMatrix.strict
            )
        }
        let columns = others.filter { kinds[node * count + $0] != DistanceMatrix.unbounded }.map { column in
            (
                column: column,
                tail: values[node * count + column],
                isStrict: kinds[node * count + column] == DistanceMatrix.strict
            )
        }
        shorten(rows, columns, from: node, to: node, .none)
    }
    
    /// Sets the cell of each row and each column to the most through `from` and `to`, where it is tighter: the most
    /// `through` gives from the row to `to`, by a bound derived from the branches at `levels`, and then `tail`.
    private mutating func shorten(
        _ rows: [(row: Int, through: Bound)],
        _ columns: [(column: Int, tail: Bound)],
        from: Int,
        to: Int,
        _ levels: DecisionLevels
    ) {
        for (row, through) in rows {
            let head = self.levels(at: row * count + from).union(levels)
            for (column, tail) in columns {
                let path = head.union(self.levels(at: to * count + column))
                set(row * count + column, to: through.adding(tail), path)
            }
        }
    }
    
    /// `close(from:to:_:)` in `Int` where every value is held in `values`: `false`, changing nothing, where a path
    /// through the bound leaves `Int`'s range before any cell is set.
    private mutating func closeNarrowly(
        from: Int,
        to: Int,
        _ value: Int,
        _ isStrict: Bool,
        _ levels: DecisionLevels
    ) -> Bool {
        guard let (rows, columns) = paths(from: from, to: to, value, isStrict) else { return false }
        
        shorten(rows, columns, from: from, to: to, levels)
        
        return true
    }
    
    /// `shorten(_:_:from:to:_:)` in `Int` where every value is held in `values`; a sum that leaves `Int`'s range is set
    /// exactly.
    private mutating func shorten(
        _ rows: [(row: Int, through: Int, isStrict: Bool)],
        _ columns: [(column: Int, tail: Int, isStrict: Bool)],
        from: Int,
        to: Int,
        _ levels: DecisionLevels
    ) {
        // The cells are read and set in place, taken out so that noting one reads no storage being changed.
        let isRecording = changes != nil
        var (values, kinds) = (self.values, self.kinds)
        (self.values, self.kinds) = ([], [])
        var past: [(index: Int, path: Bound, levels: DecisionLevels)] = []
        values.withUnsafeMutableBufferPointer { values in
            kinds.withUnsafeMutableBufferPointer { kinds in
                for row in rows {
                    let start = row.row * count
                    let head = self.levels(at: start + from).union(levels)
                    for column in columns {
                        let index = start + column.column
                        let isPathStrict = row.isStrict || column.isStrict
                        let (path, isOverflow) = row.through.addingReportingOverflow(column.tail)
                        guard !isOverflow else {
                            let path = Bound(BigInteger(row.through) + BigInteger(column.tail), isStrict: isPathStrict)
                            let read = head.union(self.levels(at: to * count + column.column))
                            past.append((index: index, path: path, levels: read))
                            continue
                        }
                        
                        let (held, kind) = (values[index], kinds[index])
                        guard Self.isTighter(path, isPathStrict, than: held, kind) else { continue }
                        
                        if isRecording {
                            note(index, held, kind, head.union(self.levels(at: to * count + column.column)))
                        }
                        kinds[index] = isPathStrict ? DistanceMatrix.strict : DistanceMatrix.bounded
                        values[index] = path
                    }
                }
            }
        }
        (self.values, self.kinds) = (values, kinds)
        for (index, path, levels) in past {
            set(index, to: path, levels)
        }
    }
    
    /// The rows and the columns the new bound shortens, each with the most through the bound from its row and the most
    /// to its column after it; `nil` where a path through the bound leaves `Int`'s range.
    private func paths(
        from: Int,
        to: Int,
        _ value: Int,
        _ isStrict: Bool
    ) -> (rows: [(row: Int, through: Int, isStrict: Bool)], columns: [(column: Int, tail: Int, isStrict: Bool)])? {
        var rows: [(row: Int, through: Int, isStrict: Bool)] = []
        var columns: [(column: Int, tail: Int, isStrict: Bool)] = []
        let isHeld = values.withUnsafeBufferPointer { values in
            kinds.withUnsafeBufferPointer { kinds in
                for node in 0..<count {
                    let (row, column) = (node * count, to * count + node)
                    let headKind = kinds[row + from]
                    if headKind != DistanceMatrix.unbounded {
                        let (through, isOverflow) = values[row + from].addingReportingOverflow(value)
                        guard !isOverflow else { return false }
                        
                        let isThroughStrict = isStrict || headKind == DistanceMatrix.strict
                        if Self.isTighter(through, isThroughStrict, than: values[row + to], kinds[row + to]) {
                            rows.append((row: node, through: through, isStrict: isThroughStrict))
                        }
                    }
                    let tailKind = kinds[column]
                    if tailKind != DistanceMatrix.unbounded {
                        let (reach, isOverflow) = value.addingReportingOverflow(values[column])
                        guard !isOverflow else { return false }
                        
                        let isTailStrict = tailKind == DistanceMatrix.strict
                        let (held, kind) = (values[from * count + node], kinds[from * count + node])
                        if Self.isTighter(reach, isStrict || isTailStrict, than: held, kind) {
                            columns.append((column: node, tail: values[column], isStrict: isTailStrict))
                        }
                    }
                }
                
                return true
            }
        }
        
        return isHeld ? (rows: rows, columns: columns) : nil
    }
    
    /// Whether a bound of `value` is tighter than one of `held` of the kind.
    private static func isTighter(_ value: Int, _ isStrict: Bool, than held: Int, _ kind: UInt8) -> Bool {
        guard kind != unbounded else { return true }
        
        return value < held || value == held && isStrict && kind != strict
    }
    
    /// Sets the cell to `bound`, derived from `levels`, where it is tighter, recording the change.
    private mutating func set(_ index: Int, to bound: Bound, _ levels: DecisionLevels) {
        guard bound.isTighter(than: cell(at: index)) else { return }
        
        if changes != nil {
            note(index, values[index], kinds[index], levels)
        }
        store(bound, at: index)
    }
    
    /// Records the cell, of `value` and `kind`, about to change to a bound derived from `levels`.
    private mutating func note(_ index: Int, _ value: Int, _ kind: UInt8, _ levels: DecisionLevels) {
        let held = self.levels(at: index)
        changes?.append((index: index, value: value, kind: kind, levels: held))
        if kind & DistanceMatrix.wide != 0, let wideValue = wideValues[index] {
            wideChanges.append(wideValue)
        }
        if self.levels.isEmpty {
            guard levels != .none else { return }
            
            self.levels = [DecisionLevels](repeating: .none, count: count * count)
        }
        self.levels[index] = levels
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
