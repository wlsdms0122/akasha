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
    let count: Int
    let length: Int
    
    // MARK: - Initializer
    init(count: Int, length: Int) {
        self.count = count
        self.length = length
    }
    
    /// Of `measure` on `grid`. A key moves granules of its unit, and a move of a multiple of that unit's period moves
    /// every granule of the unit and of the units after it, the later keys' units, onto a granule alike, all by one
    /// length, so it comes out of every later key unchanged. `count` is the least number that makes each key's number
    /// times it such a multiple: 1 where every key's unit has granules alike, as days of one length do.
    init(_ measure: SpanMeasure, in grid: CalendarGrid) throws(TimeOverflow) {
        var count = 1
        var periods: [Int] = []
        for key in measure.keys {
            let period = try grid.period(of: key.level)
            periods.append(period)
            count = try Self.leastCommonMultiple(count, period / Self.greatestCommonDivisor(key.count, period))
        }
        var length = 0
        for (key, period) in zip(measure.keys, periods) {
            let divisor = Self.greatestCommonDivisor(key.count, period)
            let periodsMoved = try (key.count / divisor).multiplied(by: count / (period / divisor))
            let periodLength = try grid.start(of: try grid.positions(ofIndex: period, level: key.level))
            length = try length.adding(try periodsMoved.multiplied(by: periodLength))
        }
        
        self.init(count: count, length: try grid.instant(length))
    }
    
    // MARK: - Public
    /// `count` and `length` each times `factor`: the granules repeat after that many as well.
    func multiplied(by factor: Int) throws(TimeOverflow) -> Periodicity {
        Periodicity(count: try count.multiplied(by: factor), length: try length.multiplied(by: factor))
    }
    
    /// The least multiple of it whose length is a multiple of `length` too, the length after which the granules of
    /// another granularity a window reads repeat.
    func common(with length: Int) throws(TimeOverflow) -> Periodicity {
        try multiplied(by: length / Self.greatestCommonDivisor(self.length, length))
    }
    
    /// The least multiple of it that moves every start of `granularity` onto one of its starts alike: its unit's
    /// granules repeat after its period and its starts after its stride, so both repeat after their least common
    /// multiple, which the filter of a partial date admits alike since it reads only how many children a granule holds.
    func common(with granularity: Granularity) throws(TimeOverflow) -> Periodicity {
        let grid = granularity.grid
        let level = granularity.unit.level
        let granules = try Self.leastCommonMultiple(try grid.period(of: level), granularity.unit.stride)
        let own = try grid.start(of: try grid.positions(ofIndex: granules, level: level))
        
        return try common(with: try grid.instant(own))
    }
    
    /// It at the least count that `other.count` divides as well, so that two spans placed after one granule, as a
    /// range's `least` and `most` are, repeat together.
    func matched(to other: Periodicity) throws(TimeOverflow) -> Periodicity {
        try multiplied(by: try Self.leastCommonMultiple(count, other.count) / count)
    }
    
    // MARK: - Private
    /// Of two non-negative numbers not both 0.
    private static func greatestCommonDivisor(_ first: Int, _ second: Int) -> Int {
        var (larger, smaller) = (first, second)
        while smaller != 0 {
            (larger, smaller) = (smaller, larger % smaller)
        }
        
        return larger
    }
    
    private static func leastCommonMultiple(_ first: Int, _ second: Int) throws(TimeOverflow) -> Int {
        try (first / greatestCommonDivisor(first, second)).multiplied(by: second)
    }
}
