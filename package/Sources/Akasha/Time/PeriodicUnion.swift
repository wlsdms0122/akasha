//
//  PeriodicUnion.swift
//  Akasha
//

/// A union of windows (`WindowUnion`) without a range, at instants: its calendar starts `start` past a node, and so
/// does the calendar of a part list its windows are taken in, so its windows lie at fixed instants past that node,
/// which `windows(from:to:)` lists. Its starts repeat after the period of each granularity it reads.
struct PeriodicUnion {
    // MARK: - Property
    /// Where a window lies in the granule starting at an instant.
    enum Edges {
        /// From `from` past the granule's start up to `to` past it, or, where `closing` is given, past its first start
        /// after it: the granule's end for the union's own granularity.
        case part(from: BigInteger, to: BigInteger, closing: Granularity?)
        /// The first window of a part, from `from` past a granule of `granularity` up to `to` past it, or past the
        /// first start of `closing` after it, starting at or after `offset` past the granule's start; that calendar
        /// starts `start` past the node.
        case cross(
            offset: BigInteger,
            granularity: Granularity,
            start: BigInteger,
            from: BigInteger,
            to: BigInteger,
            closing: Granularity?
        )
    }
    
    let granularity: Granularity
    let start: BigInteger
    let count: BigInteger
    let edges: Edges
    
    /// The granularities whose starts place its windows, but for a `closing`: moved on from one of them, it repeats
    /// after the same period.
    var granularities: [Granularity] {
        guard case let .cross(_, other, _, _, _, _) = edges else { return [granularity] }
        
        return [granularity, other]
    }
    
    // MARK: - Initializer
    init(granularity: Granularity, start: BigInteger, count: BigInteger, edges: Edges) {
        self.granularity = granularity
        self.start = start
        self.count = count
        self.edges = edges
    }
    
    // MARK: - Public
    /// At most how many of its windows meet a stretch `length` long: one for each shortest granule in it, and those
    /// that reach into it from before.
    func windowCount(over length: BigInteger) -> BigInteger {
        length / granularity.lengths().lowerBound + count + 1
    }
    
    /// Its windows that hold an instant from `lower` up to and not including `upper`, in order, as instants past the
    /// node; they are disjoint, and their starts and ends never move back as their granules move on.
    func windows(from lower: BigInteger, to upper: BigInteger) -> [(start: BigInteger, end: BigInteger)] {
        guard var granule = granularity.floor(lower - start) else { return [] }
        
        var stepped: BigInteger = 0
        while stepped < count {
            guard let previous = granularity.previous(granule) else { break }
            
            granule = previous
            stepped += 1
        }
        var windows: [(start: BigInteger, end: BigInteger)] = []
        while true {
            let window = self.window(at: granule)
            guard window.start < upper else { break }
            
            if window.end > lower {
                windows.append(window)
            }
            guard let next = granularity.next(granule) else { break }
            
            granule = next
        }
        
        return windows
    }
    
    // MARK: - Private
    /// The window of the granule starting at `granule`, an instant from its calendar's start, as instants past the
    /// node. A granularity that admits a granule admits one within every granule of its first unit, so every granule
    /// it reads has a next one.
    private func window(at granule: BigInteger) -> (start: BigInteger, end: BigInteger) {
        switch edges {
        case let .part(from, to, closing):
            guard let end = closing.map({ $0.next(granule) }) ?? granule else {
                preconditionFailure("an admitted granule has a next one")
            }
            
            return (start: start + granule + from, end: start + end + to)
            
        case let .cross(offset, other, otherStart, from, to, closing):
            let earliest = start + granule + offset - otherStart - from
            guard
                let crossGranule = other.ceil(earliest),
                let end = closing.map({ $0.next(crossGranule) }) ?? crossGranule
            else {
                preconditionFailure("an admitted granule has a next one")
            }
            
            return (start: otherStart + crossGranule + from, end: otherStart + end + to)
        }
    }
}
