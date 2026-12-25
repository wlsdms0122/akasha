//
//  DeltaRational.swift
//  Akasha
//

/// The number `rational + delta * δ`, where δ is a positive infinitesimal: ordered by `rational`, then by `delta`. A
/// strict bound `x < c` is `x <= c - δ`, and `x > c` is `x >= c + δ`.
struct DeltaRational: Hashable, Comparable, CustomStringConvertible {
    // MARK: - Property
    static let zero = DeltaRational(.zero)
    
    let rational: Rational
    let delta: Rational
    
    /// As the least of a quantity over a set where this is its minimum: the greatest integer no value is below,
    /// strict where no value equals it.
    var lowerIntegerBound: IntegerBound {
        IntegerBound(value: rational.floor, isStrict: !delta.isZero || !rational.isInteger)
    }
    
    /// As the most of a quantity over a set where this is its maximum: the least integer no value is above, strict
    /// where no value equals it.
    var upperIntegerBound: IntegerBound {
        IntegerBound(value: rational.ceiling, isStrict: !delta.isZero || !rational.isInteger)
    }
    
    var description: String {
        delta.isZero ? rational.description : "\(rational) + \(delta)δ"
    }
    
    // MARK: - Initializer
    init(_ rational: Rational, delta: Rational = .zero) {
        self.rational = rational
        self.delta = delta
    }
    
    // MARK: - Public
    static func < (lhs: DeltaRational, rhs: DeltaRational) -> Bool {
        lhs.rational < rhs.rational || lhs.rational == rhs.rational && lhs.delta < rhs.delta
    }
    
    static func + (lhs: DeltaRational, rhs: DeltaRational) -> DeltaRational {
        DeltaRational(lhs.rational + rhs.rational, delta: lhs.delta + rhs.delta)
    }
    
    static func - (lhs: DeltaRational, rhs: DeltaRational) -> DeltaRational {
        DeltaRational(lhs.rational - rhs.rational, delta: lhs.delta - rhs.delta)
    }
    
    static func * (lhs: DeltaRational, rhs: Rational) -> DeltaRational {
        DeltaRational(lhs.rational * rhs, delta: lhs.delta * rhs)
    }
    
    /// The quotient; `rhs` is not zero.
    static func / (lhs: DeltaRational, rhs: Rational) -> DeltaRational {
        DeltaRational(lhs.rational / rhs, delta: lhs.delta / rhs)
    }
    
    /// The largest δ up to 1 at which `low <= high` holds as rationals, given that it holds as δ-rationals.
    static func largestDelta(below low: DeltaRational, above high: DeltaRational) -> Rational {
        guard low.rational < high.rational, high.delta < low.delta else { return .one }
        
        return min(.one, (high.rational - low.rational) / (low.delta - high.delta))
    }
    
    /// The rational it is where δ is `delta`.
    func value(at delta: Rational) -> Rational {
        rational + self.delta * delta
    }
    
    // MARK: - Private
}

