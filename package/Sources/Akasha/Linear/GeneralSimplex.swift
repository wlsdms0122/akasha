//
//  GeneralSimplex.swift
//  Akasha
//

/// Linear real arithmetic by the general simplex of Dutertre and de Moura over variables `0..<variableCount`, variable
/// 0 the constant 0, and a slack variable after them for each term added, basic in its row of the tableau at first.
/// Bounds are δ-rationals, asserted with identifiers and undone to a mark; the tableau keeps its rows. Infeasible
/// bounds give a Farkas explanation. Pivots choose by Bland's rule: the least variable that can enter or leave.
struct GeneralSimplex {
    // MARK: - Property
    /// The number of variables besides the slack ones, variable 0 among them.
    let variableCount: Int
    
    /// Each basic variable's row: the coefficient of each non-basic variable it is the sum of.
    private var rows: [Int: [Int: Rational]] = [:]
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
    
    /// A mark of the assertions made so far: undoing to it takes back those made after it.
    var mark: Int {
        trail.count
    }
    
    // MARK: - Initializer
    /// No bound on `variableCount` variables, at least one.
    init(variableCount: Int) {
        precondition(variableCount >= 1, "no variable 0")
        self.variableCount = variableCount
        self.values = Array(repeating: .zero, count: variableCount)
        self.lowers = Array(repeating: nil, count: variableCount)
        self.uppers = Array(repeating: nil, count: variableCount)
    }
    
    // MARK: - Public
    /// The variable equal to `term`: variable 0 where it is empty, its variable where it is one variable with
    /// coefficient 1, and otherwise a slack variable, added as a row the first time.
    mutating func variable(of term: LinearTerm) -> Int {
        precondition(term.coefficients.keys.allSatisfy { $0 > 0 && $0 < variableCount }, "a variable out of range")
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
        var row: [Int: Rational] = [:]
        var value = DeltaRational.zero
        for (variable, coefficient) in term.coefficients {
            let factor = Rational(coefficient)
            value = value + values[variable] * factor
            for (column, entry) in rows[variable] ?? [variable: .one] {
                row[column, default: .zero] = row[column, default: .zero] + entry * factor
            }
        }
        rows[slack] = row.filter { !$0.value.isZero }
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
        if rows[variable] == nil, values[variable] < bound.value {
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
        if rows[variable] == nil, bound.value < values[variable] {
            update(variable, to: bound.value)
        }
    }
    
    /// Whether the asserted bounds have a solution, moving the values to one where they do.
    mutating func check() -> SimplexCheck {
        if let conflict {
            return .infeasible(explanation: conflict)
        }
        
        while let basic = rows.keys.filter({ !isWithinBounds($0) }).min(), let row = rows[basic] {
            let isIncreasing = lowers[basic].map { values[basic] < $0.value } ?? false
            let entering = row.keys.sorted().first { variable in
                canMove(variable, isIncreasing: ((row[variable]?.signum ?? 0) > 0) == isIncreasing)
            }
            guard let entering else {
                return .infeasible(explanation: explanation(of: basic, row: row, isIncreasing: isIncreasing))
            }
            
            let target = isIncreasing ? lowers[basic]?.value : uppers[basic]?.value
            pivotAndUpdate(basic, entering, to: target ?? values[basic])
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
    
    /// A value of each variable in `0..<variableCount` meeting every asserted bound, strict ones strictly: the solution
    /// found with δ the least of 1 and each positive number past which a bound would fail. `nil` where the bounds have
    /// no solution.
    mutating func model() -> [Rational]? {
        guard check() == .feasible else { return nil }
        
        var delta = Rational.one
        for variable in values.indices {
            if let lower = lowers[variable] {
                delta = min(delta, largestDelta(below: lower.value, above: values[variable]))
            }
            if let upper = uppers[variable] {
                delta = min(delta, largestDelta(below: values[variable], above: upper.value))
            }
        }
        
        return (0..<variableCount).map { values[$0].value(at: delta) }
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
    
    /// The bounds that keep `basic` from moving up to its lower bound, or down to its upper where `isIncreasing` is
    /// false: its own, and the one each non-basic variable of its row lies at.
    private func explanation(of basic: Int, row: [Int: Rational], isIncreasing: Bool) -> Set<Int> {
        let own = isIncreasing ? lowers[basic] : uppers[basic]
        let blocking = row.compactMap { variable, coefficient in
            (coefficient.signum > 0) == isIncreasing ? uppers[variable] : lowers[variable]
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
            let row = rows[target] ?? [target: .one]
            let entering = row.keys.sorted().first { variable in
                canMove(variable, isIncreasing: ((row[variable]?.signum ?? 0) > 0) == isIncreasing)
            }
            guard let entering, let coefficient = row[entering] else { return .bounded(values[target]) }
            
            let isRising = (coefficient.signum > 0) == isIncreasing
            guard let (step, leaving) = ratioTest(entering, isRising: isRising) else { return .unbounded }
            
            if let leaving {
                pivotAndUpdate(leaving.variable, entering, to: leaving.value)
            } else {
                update(entering, to: isRising ? values[entering] + step : values[entering] - step)
            }
        }
    }
    
    /// How far the non-basic `entering` moves, up where `isRising`, before it or a basic variable meets a bound, and
    /// that basic variable with the bound's value: the least such, by index on a tie, `nil` where `entering` meets
    /// its own first. `nil` where nothing stops it.
    private func ratioTest(
        _ entering: Int,
        isRising: Bool
    ) -> (step: DeltaRational, leaving: (variable: Int, value: DeltaRational)?)? {
        let own = isRising ? uppers[entering] : lowers[entering]
        var step = own.map { isRising ? $0.value - values[entering] : values[entering] - $0.value }
        var leaving: (variable: Int, value: DeltaRational)?
        for basic in rows.keys.sorted() {
            guard let coefficient = rows[basic]?[entering] else { continue }
            
            let isBasicRising = (coefficient.signum > 0) == isRising
            guard let bound = isBasicRising ? uppers[basic] : lowers[basic] else { continue }
            
            let distance = isBasicRising ? bound.value - values[basic] : values[basic] - bound.value
            let limit = distance / (coefficient.signum > 0 ? coefficient : -coefficient)
            if step.map({ limit < $0 }) ?? true {
                step = limit
                leaving = (variable: basic, value: bound.value)
            }
        }
        
        return step.map { (step: $0, leaving: leaving) }
    }
    
    /// Sets the non-basic `variable` to `value`, carrying the change to every basic variable.
    private mutating func update(_ variable: Int, to value: DeltaRational) {
        let change = value - values[variable]
        for (basic, row) in rows {
            if let coefficient = row[variable] {
                values[basic] = values[basic] + change * coefficient
            }
        }
        values[variable] = value
    }
    
    /// Sets the basic `basic` to `value` by moving the non-basic `entering`, then swaps them in the tableau.
    private mutating func pivotAndUpdate(_ basic: Int, _ entering: Int, to value: DeltaRational) {
        guard let coefficient = rows[basic]?[entering] else { return }
        
        let change = (value - values[basic]) / coefficient
        for (other, row) in rows where other != basic {
            if let entry = row[entering] {
                values[other] = values[other] + change * entry
            }
        }
        values[basic] = value
        values[entering] = values[entering] + change
        pivot(basic, entering)
    }
    
    /// Makes `entering` basic in the row of `basic`, which becomes non-basic.
    private mutating func pivot(_ basic: Int, _ entering: Int) {
        guard var row = rows.removeValue(forKey: basic), let coefficient = row.removeValue(forKey: entering) else {
            return
        }
        
        var solved: [Int: Rational] = [basic: .one / coefficient]
        for (variable, entry) in row {
            solved[variable] = -entry / coefficient
        }
        for other in Array(rows.keys) {
            guard var updated = rows[other], let factor = updated.removeValue(forKey: entering) else { continue }
            
            for (variable, entry) in solved {
                let sum = updated[variable, default: .zero] + factor * entry
                updated[variable] = sum.isZero ? nil : sum
            }
            rows[other] = updated
        }
        rows[entering] = solved
    }
    
    /// The largest δ up to 1 at which `low <= high` holds as rationals, given that it holds as δ-rationals.
    private func largestDelta(below low: DeltaRational, above high: DeltaRational) -> Rational {
        guard low.rational < high.rational, high.delta < low.delta else { return .one }
        
        return (high.rational - low.rational) / (low.delta - high.delta)
    }
}

