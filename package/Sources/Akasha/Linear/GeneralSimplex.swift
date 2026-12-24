//
//  GeneralSimplex.swift
//  Akasha
//

/// Linear real arithmetic by the general simplex of Dutertre and de Moura over variables, variable 0 the constant 0,
/// and a slack variable for each term added, basic in its row of the tableau at first, all numbered as they are added.
/// Bounds are δ-rationals, asserted with identifiers and undone to a mark; the tableau keeps its rows. Infeasible
/// bounds give a Farkas explanation. Pivots choose by Bland's rule: the least variable that can enter or leave.
struct GeneralSimplex {
    // MARK: - Property
    /// The coefficients of the tableau, by row and then by column: the basic variable of a row is the sum of the
    /// non-basic variable of each column times its coefficient there.
    private var table: [[Rational]] = []
    /// The basic variable of each row.
    private var basics: [Int] = []
    /// The non-basic variable of each column.
    private var columns: [Int]
    /// The row of each variable, or `nil` where it is non-basic.
    private var rowsByVariable: [Int?]
    /// The column of each variable, or `nil` where it is basic.
    private var columnsByVariable: [Int?]
    /// The value of each variable: every row holds, and each non-basic variable lies within its bounds.
    private var values: [DeltaRational]
    /// The lower bound asserted on each variable, the tightest so far.
    private var lowers: [AssertedBound?]
    /// The upper bound asserted on each variable, the tightest so far.
    private var uppers: [AssertedBound?]
    /// The slack variable equal to each term added.
    private var slacks: [LinearTerm: Int] = [:]
    /// Each change an assertion made, in order, for `undo(to:)`.
    private var trail: [SimplexTrailEntry] = []
    /// The explanation of two bounds asserted on one variable that cross, or of a bound on variable 0 that excludes 0.
    private var conflict: Set<Int>?
    
    /// The number of variables, the slack ones among them.
    var variableCount: Int {
        values.count
    }
    /// A mark of the assertions made so far: undoing to it takes back those made after it.
    var mark: Int {
        trail.count
    }
    /// The largest δ up to 1 at which the values meet every asserted bound as rationals, given that they do as
    /// δ-rationals.
    var largestDelta: Rational {
        values.indices.reduce(.one) { delta, variable in
            let below = lowers[variable].map { DeltaRational.largestDelta(below: $0.value, above: values[variable]) }
            let above = uppers[variable].map { DeltaRational.largestDelta(below: values[variable], above: $0.value) }
            
            return min(delta, below ?? .one, above ?? .one)
        }
    }
    
    // MARK: - Initializer
    /// No bound on `variableCount` variables, at least one, each at 0.
    init(variableCount: Int) {
        precondition(variableCount > 0, "no variable 0")
        self.values = Array(repeating: .zero, count: variableCount)
        self.columns = Array(values.indices)
        self.rowsByVariable = Array(repeating: nil, count: variableCount)
        self.columnsByVariable = Array(values.indices)
        self.lowers = Array(repeating: nil, count: variableCount)
        self.uppers = Array(repeating: nil, count: variableCount)
    }
    
    // MARK: - Public
    /// Adds a variable at `value`, which `check()` moves it from, under no bound.
    mutating func addVariable(at value: DeltaRational) -> Int {
        let variable = values.count
        for row in table.indices {
            table[row].append(.zero)
        }
        rowsByVariable.append(nil)
        columnsByVariable.append(columns.count)
        columns.append(variable)
        values.append(value)
        lowers.append(nil)
        uppers.append(nil)
        
        return variable
    }
    
    /// The variable equal to `term`: variable 0 where it is empty, its variable where it is one variable with
    /// coefficient 1, and otherwise a slack variable, added as a row the first time.
    mutating func variable(of term: LinearTerm) -> Int {
        precondition(term.coefficients.keys.allSatisfy { $0 > 0 && $0 < values.count }, "a variable out of range")
        if term.coefficients.isEmpty {
            return 0
        }
        if term.coefficients.count == 1, let (variable, coefficient) = term.coefficients.first, coefficient == 1 {
            return variable
        }
        if let slack = slacks[term] {
            return slack
        }
        
        let slack = values.count
        var row = Array(repeating: Rational.zero, count: columns.count)
        var value = DeltaRational.zero
        for (variable, coefficient) in term.coefficients {
            let factor = Rational(coefficient)
            value = value + values[variable] * factor
            if let column = columnsByVariable[variable] {
                row[column] = row[column] + factor
            } else if let held = rowsByVariable[variable] {
                for (column, entry) in table[held].enumerated() where !entry.isZero {
                    row[column] = row[column] + entry * factor
                }
            }
        }
        rowsByVariable.append(table.count)
        columnsByVariable.append(nil)
        basics.append(slack)
        table.append(row)
        values.append(value)
        lowers.append(nil)
        uppers.append(nil)
        slacks[term] = slack
        
        return slack
    }
    
    /// Asserts `variable >= value`, or `variable > value` where `isStrict`, under `identifier`. A bound on variable 0
    /// is checked against 0 at once.
    mutating func assertLower(_ variable: Int, atLeast value: Rational, isStrict: Bool, identifier: Int) {
        let bound = AssertedBound(value: DeltaRational(value, delta: isStrict ? .one : .zero), identifier: identifier)
        guard conflict == nil else { return }
        guard variable != 0 else {
            if DeltaRational.zero < bound.value {
                recordConflict([identifier])
            }
            return
        }
        if let lower = lowers[variable], bound.value <= lower.value {
            return
        }
        if let upper = uppers[variable], upper.value < bound.value {
            recordConflict([identifier, upper.identifier])
            return
        }
        
        trail.append(.lower(variable: variable, previous: lowers[variable]))
        lowers[variable] = bound
        if rowsByVariable[variable] == nil, values[variable] < bound.value {
            update(variable, to: bound.value)
        }
    }
    
    /// Asserts `variable <= value`, or `variable < value` where `isStrict`, under `identifier`. A bound on variable 0
    /// is checked against 0 at once.
    mutating func assertUpper(_ variable: Int, atMost value: Rational, isStrict: Bool, identifier: Int) {
        let delta = isStrict ? -Rational.one : .zero
        let bound = AssertedBound(value: DeltaRational(value, delta: delta), identifier: identifier)
        guard conflict == nil else { return }
        guard variable != 0 else {
            if bound.value < DeltaRational.zero {
                recordConflict([identifier])
            }
            return
        }
        if let upper = uppers[variable], upper.value <= bound.value {
            return
        }
        if let lower = lowers[variable], bound.value < lower.value {
            recordConflict([identifier, lower.identifier])
            return
        }
        
        trail.append(.upper(variable: variable, previous: uppers[variable]))
        uppers[variable] = bound
        if rowsByVariable[variable] == nil, bound.value < values[variable] {
            update(variable, to: bound.value)
        }
    }
    
    /// Whether the asserted bounds have a solution, moving the values to one where they do.
    mutating func check() -> SimplexCheck {
        if let conflict {
            return .infeasible(explanation: conflict)
        }
        
        while let row = basics.indices.filter({ !isWithinBounds(basics[$0]) }).min(by: { basics[$0] < basics[$1] }) {
            let basic = basics[row]
            let isIncreasing = lowers[basic].map { values[basic] < $0.value } ?? false
            guard let column = entering(row, isIncreasing: isIncreasing) else {
                return .infeasible(explanation: explanation(of: row, isIncreasing: isIncreasing))
            }
            
            let target = isIncreasing ? lowers[basic]?.value : uppers[basic]?.value
            pivotAndUpdate(row, column, to: target ?? values[basic])
        }
        
        return .feasible
    }
    
    /// Takes back every assertion made after `mark`.
    mutating func undo(to mark: Int) {
        while trail.count > mark {
            switch trail.removeLast() {
            case let .lower(variable, previous):
                lowers[variable] = previous
                
            case let .upper(variable, previous):
                uppers[variable] = previous
                
            case .conflict:
                conflict = nil
            }
        }
    }
    
    /// The least value of `term` under the asserted bounds.
    mutating func minimum(of term: LinearTerm) -> SimplexOptimum {
        optimum(of: term, isIncreasing: false)
    }
    
    /// The most value of `term` under the asserted bounds.
    mutating func maximum(of term: LinearTerm) -> SimplexOptimum {
        optimum(of: term, isIncreasing: true)
    }
    
    /// A value of each variable meeting every asserted bound, strict ones strictly: the solution found, with δ the
    /// least of 1 and each positive number past which a bound would fail. `nil` where the bounds have no solution.
    mutating func model() -> [Rational]? {
        guard check() == .feasible else { return nil }
        
        let delta = largestDelta
        
        return values.map { $0.value(at: delta) }
    }
    
    /// The value the variable was last moved to.
    func value(of variable: Int) -> DeltaRational {
        values[variable]
    }
    
    // MARK: - Private
    /// Records `explanation` as the conflict, on the trail so that undoing past it clears it.
    private mutating func recordConflict(_ explanation: Set<Int>) {
        trail.append(.conflict)
        conflict = explanation
    }
    
    /// Whether the variable's value lies within its bounds.
    private func isWithinBounds(_ variable: Int) -> Bool {
        let value = values[variable]
        
        let isAboveLower = lowers[variable].map { $0.value <= value } ?? true
        
        return isAboveLower && (uppers[variable].map { value <= $0.value } ?? true)
    }
    
    /// Whether a non-basic variable may move up, or down where `isIncreasing` is false, within its bounds.
    private func canMove(_ variable: Int, isIncreasing: Bool) -> Bool {
        if isIncreasing {
            return uppers[variable].map { values[variable] < $0.value } ?? true
        }
        
        return lowers[variable].map { $0.value < values[variable] } ?? true
    }
    
    /// The column of the least non-basic variable that moves the row's basic variable up, or down where `isIncreasing`
    /// is false, within its own bounds; `nil` where none does.
    private func entering(_ row: Int, isIncreasing: Bool) -> Int? {
        var least: Int?
        for (column, coefficient) in table[row].enumerated() where !coefficient.isZero {
            guard
                least.map({ columns[column] < columns[$0] }) ?? true,
                canMove(columns[column], isIncreasing: (coefficient.signum > 0) == isIncreasing)
            else {
                continue
            }
            
            least = column
        }
        
        return least
    }
    
    /// The bounds that keep the row's basic variable from moving up to its lower bound, or down to its upper where
    /// `isIncreasing` is false: its own, and the one each non-basic variable of its row lies at.
    private func explanation(of row: Int, isIncreasing: Bool) -> Set<Int> {
        let own = isIncreasing ? lowers[basics[row]] : uppers[basics[row]]
        let blocking = zip(columns, table[row]).compactMap { variable, coefficient -> AssertedBound? in
            guard !coefficient.isZero else { return nil }
            
            return (coefficient.signum > 0) == isIncreasing ? uppers[variable] : lowers[variable]
        }
        
        return Set(([own].compactMap { $0 } + blocking).map(\.identifier))
    }
    
    /// The optimum of `term`, the most where `isIncreasing`: moves the variable of `term` toward it by primal simplex
    /// steps until no non-basic variable improves it.
    private mutating func optimum(of term: LinearTerm, isIncreasing: Bool) -> SimplexOptimum {
        let target = variable(of: term)
        if case let .infeasible(explanation) = check() {
            return .infeasible(explanation: explanation)
        }
        guard target != 0 else { return .bounded(.zero) }
        
        while true {
            let row = rowsByVariable[target]
            let moving = row.map { entering($0, isIncreasing: isIncreasing) }
                ?? (canMove(target, isIncreasing: isIncreasing) ? columnsByVariable[target] : nil)
            guard let column = moving else { return .bounded(values[target]) }
            
            let entering = columns[column]
            let isRising = row.map { (table[$0][column].signum > 0) == isIncreasing } ?? isIncreasing
            guard let (step, leaving) = ratioTest(column, isRising: isRising) else { return .unbounded }
            
            if let leaving {
                pivotAndUpdate(leaving.row, column, to: leaving.value)
            } else {
                update(entering, to: isRising ? values[entering] + step : values[entering] - step)
            }
        }
    }
    
    /// How far the column's non-basic variable moves, up where `isRising`, before it or a basic variable meets a bound,
    /// and the row of that basic variable with the bound's value: the least such, by index on a tie, `nil` where the
    /// column's meets its own first. `nil` where nothing stops it.
    private func ratioTest(
        _ column: Int,
        isRising: Bool
    ) -> (step: DeltaRational, leaving: (row: Int, value: DeltaRational)?)? {
        let entering = columns[column]
        let own = isRising ? uppers[entering] : lowers[entering]
        var step = own.map { isRising ? $0.value - values[entering] : values[entering] - $0.value }
        var leaving: (row: Int, value: DeltaRational)?
        for row in basics.indices.sorted(by: { basics[$0] < basics[$1] }) {
            let basic = basics[row]
            let coefficient = table[row][column]
            guard !coefficient.isZero else { continue }
            
            let isBasicRising = (coefficient.signum > 0) == isRising
            guard let bound = isBasicRising ? uppers[basic] : lowers[basic] else { continue }
            
            let distance = isBasicRising ? bound.value - values[basic] : values[basic] - bound.value
            let limit = distance / (coefficient.signum > 0 ? coefficient : -coefficient)
            if step.map({ limit < $0 }) ?? true {
                step = limit
                leaving = (row: row, value: bound.value)
            }
        }
        
        return step.map { (step: $0, leaving: leaving) }
    }
    
    /// Sets the non-basic `variable` to `value`, carrying the change to every basic variable.
    private mutating func update(_ variable: Int, to value: DeltaRational) {
        guard let column = columnsByVariable[variable] else { return }
        
        let change = value - values[variable]
        for (row, basic) in basics.enumerated() where !table[row][column].isZero {
            values[basic] = values[basic] + change * table[row][column]
        }
        values[variable] = value
    }
    
    /// Sets the row's basic variable to `value` by moving the column's non-basic one, then swaps them in the tableau.
    private mutating func pivotAndUpdate(_ row: Int, _ column: Int, to value: DeltaRational) {
        let (basic, entering) = (basics[row], columns[column])
        let change = (value - values[basic]) / table[row][column]
        for (other, moved) in basics.enumerated() where other != row && !table[other][column].isZero {
            values[moved] = values[moved] + change * table[other][column]
        }
        values[basic] = value
        values[entering] = values[entering] + change
        pivot(row, column)
    }
    
    /// Swaps the row's basic variable with the column's non-basic one.
    private mutating func pivot(_ row: Int, _ column: Int) {
        let (basic, entering) = (basics[row], columns[column])
        let inverse = .one / table[row][column]
        var read: [Int] = []
        for index in columns.indices where index != column && !table[row][index].isZero {
            table[row][index] = -table[row][index] * inverse
            read.append(index)
        }
        table[row][column] = inverse
        let solved = table[row]
        for other in basics.indices where other != row && !table[other][column].isZero {
            let factor = table[other][column]
            for index in read {
                table[other][index] = table[other][index] + factor * solved[index]
            }
            table[other][column] = factor * inverse
        }
        basics[row] = entering
        columns[column] = basic
        (rowsByVariable[entering], columnsByVariable[entering]) = (row, nil)
        (rowsByVariable[basic], columnsByVariable[basic]) = (nil, column)
    }
}

