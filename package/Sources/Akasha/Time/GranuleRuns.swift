//
//  GranuleRuns.swift
//  Akasha
//

/// Granules of the unit at `level`, given as runs of their indexes that repeat every `period` granules: `runs`, in
/// order and apart, lie in the first period, and at least one is given.
struct GranuleRuns: Hashable {
    // MARK: - Property
    let level: Int
    let period: BigInteger
    let runs: [ClosedRange<BigInteger>]
    
    // MARK: - Initializer
    init(level: Int, period: BigInteger, runs: [ClosedRange<BigInteger>]) {
        self.level = level
        self.period = period
        self.runs = runs
    }
    
    // MARK: - Public
    /// The first of the granules at or after `index`.
    func first(from index: BigInteger) -> BigInteger {
        let base = index.flooredDivision(by: period) * period
        guard let run = runs.first(where: { $0.upperBound >= index - base }) else {
            return base + period + runs[0].lowerBound
        }
        
        return max(index, base + run.lowerBound)
    }
    
    /// The last of the granules at or before `index`.
    func last(through index: BigInteger) -> BigInteger {
        let base = index.flooredDivision(by: period) * period
        guard let run = runs.last(where: { $0.lowerBound <= index - base }) else {
            return base - period + runs[runs.count - 1].upperBound
        }
        
        return min(index, base + run.upperBound)
    }
    
    // MARK: - Private
}
