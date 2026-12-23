//
//  Periodicity.swift
//  Akasha
//

/// How the granules a span places after a granule repeat as the span is taken 0, 1, 2 and more times: taken `count`
/// times more it places the granule `length` granules of the reference calendar's last unit later, from every granule
/// and for every number of times. A granularity whose granules repeat so is periodical, `count` granules to a period
/// `length` long.
struct Periodicity: Equatable {
    // MARK: - Property
    let count: BigInteger
    let length: BigInteger
    
    // MARK: - Initializer
    init(count: BigInteger, length: BigInteger) {
        self.count = count
        self.length = length
    }
    
    /// Of `measure` on `grid`. A key moves granules of its unit, and a move of a multiple of that unit's period moves
    /// every granule of the unit and of the units after it, the later keys' units, onto a granule alike, all by one
    /// length, so it comes out of every later key unchanged. `count` is the least number that makes each key's number
    /// times it such a multiple: 1 where every key's unit has granules alike, as days of one length do.
    init(_ measure: SpanMeasure, in grid: CalendarGrid) {
        var count: BigInteger = 1
        var periods: [BigInteger] = []
        for key in measure.keys {
            let period = grid.period(of: key.level)
            periods.append(period)
            count = Self.leastCommonMultiple(count, period / BigInteger.gcd(key.count, period))
        }
        var length: BigInteger = 0
        for (key, period) in zip(measure.keys, periods) {
            let divisor = BigInteger.gcd(key.count, period)
            let periodsMoved = key.count / divisor * (count / (period / divisor))
            let periodLength = grid.start(of: grid.positions(ofIndex: period, level: key.level))
            length += periodsMoved * periodLength
        }
        
        self.init(count: count, length: grid.instant(length))
    }
    
    // MARK: - Public
    /// `count` and `length` each times `factor`: the granules repeat after that many as well.
    func multiplied(by factor: BigInteger) -> Periodicity {
        Periodicity(count: count * factor, length: length * factor)
    }
    
    /// The least multiple of it whose length is a multiple of `length` too, the length after which the granules of
    /// another granularity a window reads repeat.
    func common(with length: BigInteger) -> Periodicity {
        multiplied(by: length / BigInteger.gcd(self.length, length))
    }
    
    /// The least multiple of it that moves every start of `granularity` onto one of its starts alike: its unit's
    /// granules repeat after its period and its starts after its stride, so both repeat after their least common
    /// multiple, which the filter of a partial date admits alike since it reads only how many children a granule holds,
    /// and its runs after their own.
    func common(with granularity: Granularity) -> Periodicity {
        let grid = granularity.grid
        let level = granularity.unit.level
        let granules = Self.leastCommonMultiple(grid.period(of: level), granularity.unit.stride)
        let common = common(with: grid.instant(grid.start(of: grid.positions(ofIndex: granules, level: level))))
        guard let runs = granularity.runs else { return common }
        
        let own = grid.start(of: grid.positions(ofIndex: runs.period, level: runs.level))
        
        return common.common(with: grid.instant(own))
    }
    
    /// The least multiple of it that is a whole number of the first unit's granules where `step` places by a span, and
    /// moves every start of its source onto one alike: those granules are alike, so from a start that much later the
    /// step reaches one that much later.
    func common(with step: GranuleStep) -> Periodicity {
        let common = common(with: step.source)
        switch step {
        case .next:
            return common
            
        case let .placement(granularity, _, _):
            return common.common(with: granularity.grid.instant(granularity.grid.length(0, at: 0)))
            
        case let .pieces(steps):
            return steps.reduce(common) { $0.common(with: $1) }
        }
    }
    
    /// It at the least count that `other.count` divides as well, so that two spans placed after one granule, as a
    /// range's `least` and `most` are, repeat together.
    func matched(to other: Periodicity) -> Periodicity {
        multiplied(by: Self.leastCommonMultiple(count, other.count) / count)
    }
    
    // MARK: - Private
    /// Of two positive numbers.
    private static func leastCommonMultiple(_ first: BigInteger, _ second: BigInteger) -> BigInteger {
        first / BigInteger.gcd(first, second) * second
    }
}
