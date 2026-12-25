//
//  Rational.swift
//  Akasha
//

/// An exact rational number, held reduced: the numerator and the denominator share no factor but 1, and the
/// denominator is positive.
struct Rational: Hashable, Comparable, CustomStringConvertible {
    // MARK: - Property
    static let zero = Rational(0)
    static let one = Rational(1)
    
    let numerator: BigInteger
    let denominator: BigInteger
    
    var signum: Int {
        numerator.signum
    }
    
    var isZero: Bool {
        numerator.isZero
    }
    
    var isInteger: Bool {
        denominator == .one
    }
    
    /// The greatest integer not above it.
    var floor: BigInteger {
        let (quotient, remainder) = numerator.quotientAndRemainder(dividingBy: denominator)
        
        return remainder.signum < 0 ? quotient - .one : quotient
    }
    
    /// The least integer not below it.
    var ceiling: BigInteger {
        let (quotient, remainder) = numerator.quotientAndRemainder(dividingBy: denominator)
        
        return remainder.signum > 0 ? quotient + .one : quotient
    }
    
    var description: String {
        isInteger ? numerator.description : "\(numerator)/\(denominator)"
    }
    
    // MARK: - Initializer
    init(_ value: Int) {
        self.init(reducedNumerator: BigInteger(value), denominator: .one)
    }
    
    init(_ value: BigInteger) {
        self.init(reducedNumerator: value, denominator: .one)
    }
    
    /// The number `numerator / denominator`, reduced; `denominator` is not zero.
    init(numerator: BigInteger, denominator: BigInteger) {
        precondition(!denominator.isZero, "a zero denominator")
        let divisor = BigInteger.gcd(numerator, denominator)
        let signed = denominator.signum < 0 ? -divisor : divisor
        
        self.init(
            reducedNumerator: numerator.quotientAndRemainder(dividingBy: signed).quotient,
            denominator: denominator.quotientAndRemainder(dividingBy: signed).quotient
        )
    }
    
    private init(reducedNumerator: BigInteger, denominator: BigInteger) {
        self.numerator = reducedNumerator
        self.denominator = denominator
    }
    
    // MARK: - Public
    static func < (lhs: Rational, rhs: Rational) -> Bool {
        guard lhs.denominator != rhs.denominator else { return lhs.numerator < rhs.numerator }
        
        return lhs.numerator * rhs.denominator < rhs.numerator * lhs.denominator
    }
    
    static func + (lhs: Rational, rhs: Rational) -> Rational {
        guard !lhs.isInteger || !rhs.isInteger else {
            return Rational(reducedNumerator: lhs.numerator + rhs.numerator, denominator: .one)
        }
        guard lhs.denominator != rhs.denominator else {
            return Rational(numerator: lhs.numerator + rhs.numerator, denominator: lhs.denominator)
        }
        
        return Rational(
            numerator: lhs.numerator * rhs.denominator + rhs.numerator * lhs.denominator,
            denominator: lhs.denominator * rhs.denominator
        )
    }
    
    static prefix func - (operand: Rational) -> Rational {
        Rational(reducedNumerator: -operand.numerator, denominator: operand.denominator)
    }
    
    static func - (lhs: Rational, rhs: Rational) -> Rational {
        lhs + -rhs
    }
    
    static func * (lhs: Rational, rhs: Rational) -> Rational {
        guard !lhs.isInteger || !rhs.isInteger else {
            return Rational(reducedNumerator: lhs.numerator * rhs.numerator, denominator: .one)
        }
        
        return Rational(
            numerator: lhs.numerator * rhs.numerator,
            denominator: lhs.denominator * rhs.denominator
        )
    }
    
    /// The quotient; `rhs` is not zero.
    static func / (lhs: Rational, rhs: Rational) -> Rational {
        Rational(
            numerator: lhs.numerator * rhs.denominator,
            denominator: lhs.denominator * rhs.numerator
        )
    }
    
    // MARK: - Private
}

