//
//  FourierMotzkin.swift
//  AkashaTests
//

@testable import Akasha

/// Fourier-Motzkin elimination over inequalities `Σ coefficients[i] * x_i <= constant`, `<` where strict: each
/// variable eliminated by summing every pair of inequalities that bound it from opposite sides.
struct FourierMotzkin {
    // MARK: - Property
    typealias Inequality = (coefficients: [Rational], constant: Rational, isStrict: Bool)
    typealias Extreme = (value: Rational, isStrict: Bool)
    
    let inequalities: [Inequality]
    
    /// Whether some value of the variables meets every inequality.
    var isFeasible: Bool {
        let count = inequalities.first?.coefficients.count ?? 0
        let remaining = (0..<count).reduce(inequalities) { Self.eliminating($1, from: $0) }
        
        return remaining.allSatisfy(Self.holds)
    }
    
    // MARK: - Initializer
    init(_ inequalities: [Inequality]) {
        self.inequalities = inequalities
    }
    
    // MARK: - Public
    /// The least and the most `variable` takes, each strict where not reached and `nil` where unbounded on that
    /// side; `nil` where no value of the variables meets every inequality.
    func range(of variable: Int) -> (least: Extreme?, most: Extreme?)? {
        let count = inequalities.first?.coefficients.count ?? 0
        let others = (0..<count).filter { $0 != variable }
        let remaining = others.reduce(inequalities) { Self.eliminating($1, from: $0) }
        var least: Extreme?
        var most: Extreme?
        for inequality in remaining {
            let coefficient = inequality.coefficients[variable]
            if coefficient.isZero {
                guard Self.holds(inequality) else { return nil }
                
                continue
            }
            let extreme = (value: inequality.constant / coefficient, isStrict: inequality.isStrict)
            if coefficient.signum > 0 {
                most = Self.tighter(extreme, than: most, isUpper: true)
            } else {
                least = Self.tighter(extreme, than: least, isUpper: false)
            }
        }
        if
            let least,
            let most,
            most.value < least.value || most.value == least.value && (most.isStrict || least.isStrict)
        {
            return nil
        }
        
        return (least: least, most: most)
    }
    
    // MARK: - Private
    /// Whether an inequality without variables holds.
    private static func holds(_ inequality: Inequality) -> Bool {
        inequality.isStrict ? Rational.zero < inequality.constant : Rational.zero <= inequality.constant
    }
    
    private static func tighter(_ extreme: Extreme, than other: Extreme?, isUpper: Bool) -> Extreme {
        guard let other else { return extreme }
        guard extreme.value != other.value else { return extreme.isStrict ? extreme : other }
        
        return (extreme.value < other.value) == isUpper ? extreme : other
    }
    
    /// The inequalities without `variable` that hold exactly where some value of it meets `inequalities`, each
    /// scaled so its first coefficient is 1 or -1, the tightest kept of those that share their coefficients.
    private static func eliminating(_ variable: Int, from inequalities: [Inequality]) -> [Inequality] {
        let rising = inequalities.filter { $0.coefficients[variable].signum > 0 }
        let falling = inequalities.filter { $0.coefficients[variable].signum < 0 }
        var result = inequalities.filter { $0.coefficients[variable].isZero }
        for upper in rising {
            for lower in falling {
                let upperFactor = -lower.coefficients[variable]
                let lowerFactor = upper.coefficients[variable]
                result.append((
                    coefficients: zip(upper.coefficients, lower.coefficients).map {
                        $0 * upperFactor + $1 * lowerFactor
                    },
                    constant: upper.constant * upperFactor + lower.constant * lowerFactor,
                    isStrict: upper.isStrict || lower.isStrict
                ))
            }
        }
        var tightest: [[Rational]: Inequality] = [:]
        for inequality in result.map(normalized) {
            if let held = tightest[inequality.coefficients], held.constant < inequality.constant
                || held.constant == inequality.constant && (held.isStrict || !inequality.isStrict) {
                continue
            }
            tightest[inequality.coefficients] = inequality
        }
        
        return Array(tightest.values)
    }
    
    private static func normalized(_ inequality: Inequality) -> Inequality {
        guard let first = inequality.coefficients.first(where: { !$0.isZero }) else { return inequality }
        
        let scale = Rational.one / (first.signum > 0 ? first : -first)
        
        return (
            coefficients: inequality.coefficients.map { $0 * scale },
            constant: inequality.constant * scale,
            isStrict: inequality.isStrict
        )
    }
}

