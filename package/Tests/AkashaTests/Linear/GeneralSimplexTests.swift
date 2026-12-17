//
//  GeneralSimplexTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The general simplex: feasibility with Farkas explanations, optima as δ-rationals, models, and
/// backtracking, checked against Fourier-Motzkin elimination on small random systems.
@Suite("General Simplex Tests")
struct GeneralSimplexTests {
    // MARK: - Property
    /// A term with a least and a most, each with whether it is strict, `nil` where unbounded on that side.
    private typealias Constraint = (term: LinearTerm, lower: (Int, Bool)?, upper: (Int, Bool)?)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("three terms that order three differences in a cycle with one strict step have no solution")
    func refusesDifferenceCycle() {
        // Given
        // The differences are variable 1 less 2, 3 less 4 and 5 less 6; each term is one less the next.
        var sut = GeneralSimplex(variableCount: 7)
        let first = sut.variable(of: LinearTerm([
            (variable: 1, coefficient: 1),
            (variable: 2, coefficient: -1),
            (variable: 3, coefficient: -1),
            (variable: 4, coefficient: 1)
        ]))
        let second = sut.variable(of: LinearTerm([
            (variable: 3, coefficient: 1),
            (variable: 4, coefficient: -1),
            (variable: 5, coefficient: -1),
            (variable: 6, coefficient: 1)
        ]))
        let third = sut.variable(of: LinearTerm([
            (variable: 5, coefficient: 1),
            (variable: 6, coefficient: -1),
            (variable: 1, coefficient: -1),
            (variable: 2, coefficient: 1)
        ]))
        sut.assertUpper(first, atMost: .zero, isStrict: false, identifier: 1)
        sut.assertUpper(second, atMost: .zero, isStrict: false, identifier: 2)
        sut.assertUpper(third, atMost: .zero, isStrict: true, identifier: 3)
        
        // When
        let check = sut.check()
        
        // Then
        #expect(check == .infeasible(explanation: [1, 2, 3]))
    }
    
    @Test("the same cycle with no strict step has a solution")
    func acceptsDifferenceCycleWithoutStrictStep() {
        // Given
        var sut = GeneralSimplex(variableCount: 7)
        let first = sut.variable(of: LinearTerm([
            (variable: 1, coefficient: 1),
            (variable: 2, coefficient: -1),
            (variable: 3, coefficient: -1),
            (variable: 4, coefficient: 1)
        ]))
        let second = sut.variable(of: LinearTerm([
            (variable: 3, coefficient: 1),
            (variable: 4, coefficient: -1),
            (variable: 5, coefficient: -1),
            (variable: 6, coefficient: 1)
        ]))
        let third = sut.variable(of: LinearTerm([
            (variable: 5, coefficient: 1),
            (variable: 6, coefficient: -1),
            (variable: 1, coefficient: -1),
            (variable: 2, coefficient: 1)
        ]))
        sut.assertUpper(first, atMost: .zero, isStrict: false, identifier: 1)
        sut.assertUpper(second, atMost: .zero, isStrict: false, identifier: 2)
        sut.assertUpper(third, atMost: .zero, isStrict: false, identifier: 3)
        sut.assertLower(1, atLeast: Rational(25), isStrict: false, identifier: 4)
        
        // When
        let model = sut.model()
        
        // Then
        #expect(model.map { Self.holdsCycle(at: $0) } == true)
    }
    
    @Test("a fractional most through a term of coefficient 2 is the next integer, strict")
    func roundsFractionalOptimum() {
        // Given
        // (x - 0) - (0 - x) is 2x.
        var sut = GeneralSimplex(variableCount: 2)
        let doubled = sut.variable(of: LinearTerm([
            (variable: 1, coefficient: 1),
            (variable: 0, coefficient: -1),
            (variable: 0, coefficient: -1),
            (variable: 1, coefficient: 1)
        ]))
        sut.assertUpper(doubled, atMost: Rational(5), isStrict: false, identifier: 1)
        sut.assertLower(1, atLeast: .zero, isStrict: false, identifier: 2)
        
        // When
        let most = sut.maximum(of: .difference(from: 0, to: 1))
        let least = sut.minimum(of: .difference(from: 0, to: 1))
        
        // Then
        #expect(most == .bounded(DeltaRational(Rational(numerator: BigInteger(5), denominator: BigInteger(2)))))
        #expect(Self.bound(of: most, isMost: true) == IntegerBound(value: BigInteger(3), isStrict: true))
        #expect(Self.bound(of: least, isMost: false) == IntegerBound(value: .zero, isStrict: false))
    }
    
    @Test("strict bounds give optima approached by δ and a model strictly inside them")
    func keepsStrictBounds() {
        // Given
        var sut = GeneralSimplex(variableCount: 3)
        let distance = sut.variable(of: .difference(from: 1, to: 2))
        sut.assertLower(distance, atLeast: Rational(2), isStrict: true, identifier: 1)
        sut.assertUpper(distance, atMost: Rational(3), isStrict: true, identifier: 2)
        sut.assertUpper(1, atMost: .zero, isStrict: false, identifier: 3)
        sut.assertLower(1, atLeast: .zero, isStrict: false, identifier: 4)
        
        // When
        let most = sut.maximum(of: .variable(2))
        let least = sut.minimum(of: .variable(2))
        let model = sut.model()
        
        // Then
        #expect(most == .bounded(DeltaRational(Rational(3), delta: Rational(-1))))
        #expect(least == .bounded(DeltaRational(Rational(2), delta: Rational(1))))
        #expect(model.map { Rational(2) < $0[2] && $0[2] < Rational(3) && $0[0] == .zero } == true)
    }
    
    @Test("a term bounded on one side alone is unbounded on the other")
    func findsUnbounded() {
        // Given
        var sut = GeneralSimplex(variableCount: 3)
        let distance = sut.variable(of: .difference(from: 1, to: 2))
        sut.assertLower(distance, atLeast: Rational(1), isStrict: false, identifier: 1)
        
        // When
        let most = sut.maximum(of: .difference(from: 1, to: 2))
        let least = sut.minimum(of: .difference(from: 1, to: 2))
        
        // Then
        #expect(most == .unbounded)
        #expect(least == .bounded(DeltaRational(Rational(1))))
    }
    
    @Test("undoing to a mark takes back the assertions after it, and its conflict")
    func undoesToMark() {
        // Given
        var sut = GeneralSimplex(variableCount: 3)
        let distance = sut.variable(of: .difference(from: 1, to: 2))
        sut.assertUpper(distance, atMost: Rational(1), isStrict: false, identifier: 1)
        let mark = sut.mark
        sut.assertLower(2, atLeast: Rational(4), isStrict: false, identifier: 2)
        sut.assertUpper(1, atMost: Rational(2), isStrict: false, identifier: 3)
        let refused = sut.check()
        sut.assertLower(distance, atLeast: Rational(1), isStrict: true, identifier: 4)
        let crossed = sut.check()
        
        // When
        sut.undo(to: mark)
        let check = sut.check()
        let most = sut.maximum(of: .variable(2))
        
        // Then
        #expect(refused == .infeasible(explanation: [1, 2, 3]))
        #expect(crossed == .infeasible(explanation: [1, 4]))
        #expect(check == .feasible)
        #expect(most == .unbounded)
    }
    
    @Test("a bound on variable 0 that leaves out 0 has no solution alone")
    func holdsVariableZeroAtZero() {
        // Given
        var sut = GeneralSimplex(variableCount: 2)
        let zero = sut.variable(of: .difference(from: 1, to: 1))
        sut.assertUpper(zero, atMost: .zero, isStrict: false, identifier: 1)
        sut.assertLower(zero, atLeast: .zero, isStrict: true, identifier: 2)
        
        // When
        let check = sut.check()
        
        // Then
        #expect(zero == 0)
        #expect(check == .infeasible(explanation: [2]))
    }
    
    @Test("feasibility, explanations, models and optima match Fourier-Motzkin elimination on small random systems")
    func matchesFourierMotzkin() {
        // Given
        var generator = SeededGenerator(seed: 2026)
        let systems = (0..<400).map { _ in Self.system(using: &generator) }
        
        // When
        var misread: [String] = []
        var feasible = 0
        for (index, (variableCount, constraints)) in systems.enumerated() {
            var sut = GeneralSimplex(variableCount: variableCount)
            let half = constraints.count / 2
            Self.assertConstraints(constraints[..<half], from: 0, in: &sut)
            let mark = sut.mark
            Self.assertConstraints(constraints[half...], from: half, in: &sut)
            feasible += sut.check() == .feasible ? 1 : 0
            misread += Self.misreadings(of: &sut, constraints, variableCount: variableCount)
                .map { "system \(index): \($0)" }
            sut.undo(to: mark)
            let kept = Array(constraints[..<half])
            misread += Self.misreadings(of: &sut, kept, variableCount: variableCount)
                .map { "system \(index) undone: \($0)" }
        }
        
        // Then
        #expect(misread.isEmpty, "\(misread.prefix(5))")
        #expect(feasible > 100 && feasible < 300, "\(feasible) of 400 feasible")
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Whether the terms of the cycle tests hold at `values`, each difference at most the next, and variable 1 is at
    /// least 25.
    private static func holdsCycle(at values: [Rational]) -> Bool {
        let differences = [values[1] - values[2], values[3] - values[4], values[5] - values[6]]
        
        return differences[0] <= differences[1] && differences[1] <= differences[2] && differences[2] <= differences[0]
            && values[1] >= Rational(25)
    }
    
    /// The integer bound of a bounded optimum, the upper where `isMost`; `nil` where it is not bounded.
    private static func bound(of optimum: SimplexOptimum, isMost: Bool) -> IntegerBound? {
        guard case let .bounded(value) = optimum else { return nil }
        
        return isMost ? value.upperIntegerBound : value.lowerIntegerBound
    }
    
    /// A system on 2 to 4 variables besides variable 0: differences of two and terms of four, each bounded on one side
    /// or both, strict or not, by integers from -4 to 4.
    private static func system(using generator: inout SeededGenerator) -> (Int, [Constraint]) {
        let variableCount = Int.random(in: 3...5, using: &generator)
        let variable = { (generator: inout SeededGenerator) in Int.random(in: 0..<variableCount, using: &generator) }
        let constraints = (0..<Int.random(in: 2...6, using: &generator)).map { _ -> Constraint in
            let term: LinearTerm = Bool.random(using: &generator)
                ? .difference(from: variable(&generator), to: variable(&generator))
                : LinearTerm([
                    (variable: variable(&generator), coefficient: -1),
                    (variable: variable(&generator), coefficient: 1),
                    (variable: variable(&generator), coefficient: 1),
                    (variable: variable(&generator), coefficient: -1)
                ])
            let sides = Int.random(in: 0...2, using: &generator)
            let lower = Int.random(in: -4...4, using: &generator)
            let upper = Int.random(in: lower...4, using: &generator)
            
            return (
                term: term,
                lower: sides == 1 ? nil : (lower, Bool.random(using: &generator)),
                upper: sides == 2 ? nil : (upper, Bool.random(using: &generator))
            )
        }
        
        return (variableCount, constraints)
    }
    
    /// Asserts each constraint, its lower bound under identifier `2 * index` and its upper under `2 * index + 1`.
    private static func assertConstraints(
        _ constraints: ArraySlice<Constraint>,
        from start: Int,
        in sut: inout GeneralSimplex
    ) {
        for (offset, constraint) in constraints.enumerated() {
            let variable = sut.variable(of: constraint.term)
            let index = start + offset
            if let (value, isStrict) = constraint.lower {
                sut.assertLower(variable, atLeast: Rational(value), isStrict: isStrict, identifier: 2 * index)
            }
            if let (value, isStrict) = constraint.upper {
                sut.assertUpper(variable, atMost: Rational(value), isStrict: isStrict, identifier: 2 * index + 1)
            }
        }
    }
    
    /// What the simplex reads otherwise than Fourier-Motzkin elimination: feasibility; where infeasible, an
    /// explanation whose bounds have a solution; where feasible, a model that fails a bound, or an optimum of a
    /// difference of two variables or of a constraint's term.
    private static func misreadings(
        of sut: inout GeneralSimplex,
        _ constraints: [Constraint],
        variableCount: Int
    ) -> [String] {
        let inequalities = constraints.indices.flatMap {
            inequalitiesOf(constraints[$0], at: $0, variableCount: variableCount)
        }
        let reference = FourierMotzkin(inequalities.map(\.inequality))
        let check = sut.check()
        guard reference.isFeasible == (check == .feasible) else { return ["feasibility \(check)"] }
        
        if case let .infeasible(explanation) = check {
            let explaining = inequalities.filter { explanation.contains($0.identifier) }
            let explained = FourierMotzkin(explaining.map(\.inequality))
            
            return explained.isFeasible ? ["explanation \(explanation.sorted()) has a solution"] : []
        }
        var misread: [String] = []
        if let model = sut.model(), !inequalities.allSatisfy({ satisfies($0.inequality, model) }) {
            misread.append("model \(model)")
        }
        let differences = (0..<variableCount).flatMap { from in
            (0..<variableCount).filter { $0 > from }.map { LinearTerm.difference(from: from, to: $0) }
        }
        for term in differences + constraints.map(\.term) {
            let defined = inequalities.map(\.inequality) + definition(of: term, variableCount: variableCount)
            let range = FourierMotzkin(defined).range(of: variableCount)
            let least = sut.minimum(of: term)
            let most = sut.maximum(of: term)
            if !matches(least, range?.least) || !matches(most, range?.most) {
                misread.append("\(term.coefficients): \(least), \(most) for \(String(describing: range))")
            }
        }
        
        return misread
    }
    
    /// The inequalities of a constraint over the variables and one more, each with its bound's identifier.
    private static func inequalitiesOf(
        _ constraint: Constraint,
        at index: Int,
        variableCount: Int
    ) -> [(inequality: FourierMotzkin.Inequality, identifier: Int)] {
        let coefficients = coefficients(of: constraint.term, variableCount: variableCount)
        var result: [(inequality: FourierMotzkin.Inequality, identifier: Int)] = []
        if let (value, isStrict) = constraint.lower {
            let inequality = (coefficients: coefficients.map { -$0 }, constant: Rational(-value), isStrict: isStrict)
            result.append((inequality: inequality, identifier: 2 * index))
        }
        if let (value, isStrict) = constraint.upper {
            let inequality = (coefficients: coefficients, constant: Rational(value), isStrict: isStrict)
            result.append((inequality: inequality, identifier: 2 * index + 1))
        }
        
        return result
    }
    
    /// The term's coefficients over the variables and one more, which is zero in it.
    private static func coefficients(of term: LinearTerm, variableCount: Int) -> [Rational] {
        (0...variableCount).map { Rational(term.coefficients[$0] ?? 0) }
    }
    
    /// The variable after them equal to `term`, as two inequalities.
    private static func definition(of term: LinearTerm, variableCount: Int) -> [FourierMotzkin.Inequality] {
        var coefficients = coefficients(of: term, variableCount: variableCount)
        coefficients[variableCount] = Rational(-1)
        
        return [
            (coefficients: coefficients, constant: .zero, isStrict: false),
            (coefficients: coefficients.map { -$0 }, constant: .zero, isStrict: false)
        ]
    }
    
    /// Whether `model` meets the inequality, the coefficients past its values dropped.
    private static func satisfies(_ inequality: FourierMotzkin.Inequality, _ model: [Rational]) -> Bool {
        let sum = zip(inequality.coefficients, model).reduce(Rational.zero) { $0 + $1.0 * $1.1 }
        
        return inequality.isStrict ? sum < inequality.constant : sum <= inequality.constant
    }
    
    /// Whether an optimum is the extreme elimination gives: the same number, approached by δ where not reached.
    /// Whether the optimum is the extreme Fourier-Motzkin elimination finds, its δ the extreme's strictness.
    private static func matches(_ optimum: SimplexOptimum, _ extreme: FourierMotzkin.Extreme?) -> Bool {
        switch optimum {
        case let .bounded(value):
            return extreme.map { $0.value == value.rational && $0.isStrict == !value.delta.isZero } ?? false
            
        case .unbounded:
            return extreme == nil
            
        case .infeasible:
            return false
        }
    }
}

