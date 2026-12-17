//
//  DeltaRationalTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// δ-rationals: ordered by their rational part, then by their δ part, and read as integer bounds.
@Suite("Delta Rational Tests")
struct DeltaRationalTests {
    // MARK: - Property
    /// An optimum as rational numerator, denominator and δ part, whether it is a most, and the bound it reads as.
    private static let optima: [(Int, Int, Int, Bool, IntegerBound)] = [
        (5, 2, 0, true, bound(3, isStrict: true)),
        (5, 2, 0, false, bound(2, isStrict: true)),
        (2, 1, 0, false, bound(2, isStrict: false)),
        (2, 1, 1, false, bound(2, isStrict: true)),
        (3, 1, -1, true, bound(3, isStrict: true)),
        (3, 1, 0, true, bound(3, isStrict: false)),
        (-5, 2, 0, false, bound(-3, isStrict: true)),
        (-5, 2, 0, true, bound(-2, isStrict: true))
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("δ-rationals order by their rational part, then their δ part")
    func ordersLexicographically() {
        // Given
        let sut = [
            DeltaRational(Rational(3), delta: Rational(-1)),
            DeltaRational(Rational(2), delta: Rational(1)),
            DeltaRational(Rational(2)),
            DeltaRational(Rational(2), delta: Rational(-1))
        ]
        
        // When
        let sorted = sut.sorted()
        
        // Then
        #expect(sorted == sut.reversed())
    }
    
    @Test("an optimum reads as the integer bound a length is written with", arguments: 0..<8)
    func readsIntegerBound(case index: Int) {
        // Given
        let (numerator, denominator, delta, isMost, expected) = Self.optima[index]
        let sut = DeltaRational(
            Rational(numerator: BigInteger(numerator), denominator: BigInteger(denominator)),
            delta: Rational(delta)
        )
        
        // When
        let bound = isMost ? sut.upperIntegerBound : sut.lowerIntegerBound
        
        // Then
        #expect(bound == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func bound(_ value: Int, isStrict: Bool) -> IntegerBound {
        IntegerBound(value: BigInteger(value), isStrict: isStrict)
    }
}

