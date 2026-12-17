//
//  RationalTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Exact rationals: held reduced with a positive denominator, and rounded to integers either way.
@Suite("Rational Tests")
struct RationalTests {
    // MARK: - Property
    /// A rational as numerator and denominator, and its floor and ceiling.
    private static let roundings: [(Int, Int, Int, Int)] = [
        (5, 2, 2, 3),
        (-5, 2, -3, -2),
        (4, 1, 4, 4),
        (-4, 2, -2, -2),
        (1, -3, -1, 0)
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a rational is reduced, its denominator positive")
    func reduces() {
        // Given
        let sut = Rational(numerator: BigInteger(6), denominator: BigInteger(-4))
        
        // When
        let parts = (sut.numerator, sut.denominator)
        
        // Then
        #expect(parts == (BigInteger(-3), BigInteger(2)))
        #expect(Rational(numerator: .zero, denominator: BigInteger(-7)) == .zero)
    }
    
    @Test("sums, products and quotients of rationals are exact")
    func computesExactly() {
        // Given
        let sut = Self.rational(1, 2)
        
        // When
        let sum = sut + Self.rational(1, 3)
        let product = sut * Self.rational(2, 3)
        let quotient = sut / Self.rational(-1, 4)
        
        // Then
        #expect(sum == Self.rational(5, 6))
        #expect(product == Self.rational(1, 3))
        #expect(quotient == Rational(-2))
        #expect(sum - sut == Self.rational(1, 3))
        #expect(Self.rational(1, 3) < sut)
        #expect(Self.rational(-1, 2) < Self.rational(-1, 3))
    }
    
    @Test("a rational's floor and ceiling are the integers either side of it", arguments: 0..<5)
    func rounds(case index: Int) {
        // Given
        let (numerator, denominator, floor, ceiling) = Self.roundings[index]
        let sut = Self.rational(numerator, denominator)
        
        // When
        let rounded = (sut.floor, sut.ceiling)
        
        // Then
        #expect(rounded == (BigInteger(floor), BigInteger(ceiling)))
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func rational(_ numerator: Int, _ denominator: Int) -> Rational {
        Rational(numerator: BigInteger(numerator), denominator: BigInteger(denominator))
    }
}

