//
//  LinearTerm.swift
//  Akasha
//

/// A sum of variables, each times an integer coefficient. Variable 0 is the constant 0, so its coefficient is dropped,
/// and so is any coefficient of zero.
struct LinearTerm: Hashable {
    // MARK: - Property
    /// The coefficient of each variable that has one other than zero.
    let coefficients: [Int: Int]
    
    // MARK: - Initializer
    /// The sum of the coefficients each variable is given.
    init(_ coefficients: [(variable: Int, coefficient: Int)]) {
        var summed: [Int: Int] = [:]
        for (variable, coefficient) in coefficients where variable != 0 {
            summed[variable, default: 0] += coefficient
        }
        
        self.coefficients = summed.filter { $0.value != 0 }
    }
    
    // MARK: - Public
    /// The variable alone.
    static func variable(_ variable: Int) -> LinearTerm {
        LinearTerm([(variable: variable, coefficient: 1)])
    }
    
    /// `to - from`.
    static func difference(from: Int, to: Int) -> LinearTerm {
        LinearTerm([(variable: to, coefficient: 1), (variable: from, coefficient: -1)])
    }
    
    /// The same term with each coefficient negated.
    func negated() -> LinearTerm {
        LinearTerm(coefficients.map { (variable: $0.key, coefficient: -$0.value) })
    }
    
    // MARK: - Private
}
