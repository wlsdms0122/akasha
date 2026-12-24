//
//  CellSet.swift
//  Akasha
//

/// A set of instants bounded by whole instants, as the cells it holds (`CellInterval`).
struct CellSet: Equatable {
    // MARK: - Property
    static let empty = CellSet(intervals: [])
    
    /// Disjoint intervals with a cell in none between each two, in ascending order.
    let intervals: [CellInterval]
    
    var isEmpty: Bool {
        intervals.isEmpty
    }
    
    /// The intervals as the instants they hold.
    var ranges: [DistanceRange] {
        intervals.map(\.range)
    }
    
    /// The least interval that holds the set; `nil` where it is empty.
    var hull: CellInterval? {
        guard let first = intervals.first, let last = intervals.last else { return nil }
        
        return CellInterval(least: first.least, most: last.most)
    }
    
    // MARK: - Initializer
    /// The instants any of the intervals holds, joined where they overlap or are next to each other.
    init(intervals: [CellInterval]) {
        let sorted = intervals.sorted { first, second in
            guard let other = second.least else { return false }
            
            return first.least.map { $0 < other } ?? true
        }
        var joined: [CellInterval] = []
        for interval in sorted {
            guard
                let last = joined.last,
                last.most.flatMap({ most in interval.least.map { $0 <= most + 1 } }) ?? true
            else {
                joined.append(interval)
                continue
            }
            
            let most = last.most.flatMap { own in interval.most.map { max(own, $0) } }
            joined[joined.count - 1] = CellInterval(least: last.least, most: most)
        }
        
        self.intervals = joined
    }
    
    /// The instants any of the ranges, whose ends are whole instants, holds.
    init(_ ranges: [DistanceRange]) {
        self.init(intervals: ranges.compactMap { CellInterval($0) })
    }
    
    // MARK: - Public
    func union(_ other: CellSet) -> CellSet {
        CellSet(intervals: intervals + other.intervals)
    }
    
    func subtracting(_ other: CellSet) -> CellSet {
        CellSet(intervals: other.intervals.reduce(intervals) { rest, cut in rest.flatMap { $0.subtracting(cut) } })
    }
    
    func intersection(_ other: CellSet) -> CellSet {
        subtracting(subtracting(other))
    }
    
    // MARK: - Private
}
