//
//  BigIntegerTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Arbitrary precision integers: arithmetic within `Int`'s range as `Int` gives it, and past it rebuilt exactly.
@Suite("Big Integer Tests")
struct BigIntegerTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("sums, differences, products, quotients and remainders within Int's range are Int's")
    func matchesInt() {
        // Given
        var generator = SeededGenerator(seed: 7)
        let pairs = (0..<500).map { _ in
            (Int.random(in: -1_000_000...1_000_000, using: &generator), Int.random(in: -1000...1000, using: &generator))
        }
        
        // When
        let misread = pairs.filter { left, right in
            let sut = BigInteger(left)
            let other = BigInteger(right)
            let isDivisible = right == 0 || {
                let (quotient, remainder) = sut.quotientAndRemainder(dividingBy: other)
                
                return quotient.intValue == left / right && remainder.intValue == left % right
            }()
            
            return (sut + other).intValue != left + right || (sut - other).intValue != left - right
                || (sut * other).intValue != left * right || (sut < other) != (left < right) || !isDivisible
        }
        
        // Then
        #expect(misread.isEmpty)
    }
    
    @Test("a product past Int's range is written in decimal and divides back exactly")
    func dividesLargeProduct() {
        // Given
        let sut = BigInteger(Int.max) * BigInteger(Int.max)
        
        // When
        let (quotient, remainder) = sut.quotientAndRemainder(dividingBy: BigInteger(Int.max))
        
        // Then
        #expect(sut.intValue == nil)
        #expect(sut.description == "85070591730234615847396907784232501249")
        #expect(quotient == BigInteger(Int.max))
        #expect(remainder == .zero)
    }
    
    @Test("the negation of Int's least value leaves Int's range and negates back")
    func negatesLeastInt() {
        // Given
        let sut = BigInteger(Int.min)
        
        // When
        let negated = -sut
        
        // Then
        #expect(negated.intValue == nil)
        #expect(negated.description == "9223372036854775808")
        #expect(-negated == sut)
        #expect((-negated).intValue == Int.min)
        #expect(negated - .one == BigInteger(Int.max))
    }
    
    @Test("a quotient and remainder of large integers rebuild the dividend, the remainder smaller than the divisor")
    func rebuildsDividend() {
        // Given
        var generator = SeededGenerator(seed: 11)
        let large = { (generator: inout SeededGenerator, factors: Int) in
            (0..<factors).reduce(BigInteger.one) { product, _ in
                product * BigInteger(Int.random(in: Int.min...Int.max, using: &generator)) + BigInteger(
                    Int.random(in: -9...9, using: &generator)
                )
            }
        }
        let pairs = (0..<300).map { _ in
            (large(&generator, Int.random(in: 1...5, using: &generator)),
             large(&generator, Int.random(in: 1...3, using: &generator)))
        }
        
        // When
        let misread = pairs.filter { dividend, divisor in
            guard !divisor.isZero else { return false }
            
            let sut = dividend
            let (quotient, remainder) = sut.quotientAndRemainder(dividingBy: divisor)
            
            return quotient * divisor + remainder != sut || !(remainder.magnitude < divisor.magnitude)
                || remainder.signum != 0 && remainder.signum != sut.signum
        }
        
        // Then
        #expect(misread.isEmpty)
    }
    
    @Test("the greatest common divisor of two multiples of a large integer by coprime factors is that integer")
    func findsGreatestCommonDivisor() {
        // Given
        let common = BigInteger(Int.max) * BigInteger(1_000_000_007) * BigInteger(998_244_353)
        let sut = (BigInteger(-12) * common, BigInteger(35) * common)
        
        // When
        let divisor = BigInteger.gcd(sut.0, sut.1)
        
        // Then
        #expect(divisor == common)
        #expect(BigInteger.gcd(BigInteger(12), BigInteger(-18)) == BigInteger(6))
        #expect(BigInteger.gcd(.zero, BigInteger(-5)) == BigInteger(5))
    }
    
    // MARK: - Public
    // MARK: - Private
}

