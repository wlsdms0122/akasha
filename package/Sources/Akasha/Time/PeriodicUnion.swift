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
        /// From `from` past the granule's start up to `to` past its start, or past its end where `isToFromEnd`.
        case part(from: Int, to: Int, isToFromEnd: Bool)
        /// The first window of a part, from `from` past a granule of `granularity` up to `to` past it or past its end
        /// where `isToFromEnd`, starting at or after `offset` past the granule's start; that calendar starts `start`
        /// past the node.
        case cross(offset: Int, granularity: Granularity, start: Int, from: Int, to: Int, isToFromEnd: Bool)
    }
    
    let granularity: Granularity
    let start: Int
    let count: Int
    let edges: Edges
    
    /// The granularities whose starts place its windows.
    var granularities: [Granularity] {
        guard case let .cross(_, other, _, _, _, _) = edges else { return [granularity] }
        
        return [granularity, other]
    }
    
    // MARK: - Initializer
    init(granularity: Granularity, start: Int, count: Int, edges: Edges) {
        self.granularity = granularity
        self.start = start
        self.count = count
        self.edges = edges
    }
    
    // MARK: - Public
    /// At most how many of its windows meet a stretch `length` long: one for each shortest granule in it, and those
    /// that reach into it from before.
    func windowCount(over length: Int) throws(TimeOverflow) -> Int {
        try (length / (try granularity.lengths().lowerBound)).adding(count).adding(1)
    }
    
    /// Its windows that hold an instant from `lower` up to and not including `upper`, in order, as instants past the
    /// node; they are disjoint, and their starts and ends never move back as their granules move on.
    func windows(from lower: Int, to upper: Int) throws(TimeOverflow) -> [(start: Int, end: Int)] {
        let local = try lower.subtracting(start)
        guard var granule = try granularity.floor(local) else { return [] }
        
        for _ in 0..<count {
            guard let previous = try granularity.previous(granule) else { break }
            
            granule = previous
        }
        var windows: [(start: Int, end: Int)] = []
        while true {
            let window = try self.window(at: granule)
            guard window.start < upper else { break }
            
            if window.end > lower {
                windows.append(window)
            }
            guard let next = try granularity.next(granule) else { break }
            
            granule = next
        }
        
        return windows
    }
    
    // MARK: - Private
    /// The window of the granule starting at `granule`, an instant from its calendar's start, as instants past the
    /// node.
    private func window(at granule: Int) throws(TimeOverflow) -> (start: Int, end: Int) {
        switch edges {
        case let .part(from, to, isToFromEnd):
            let end = isToFromEnd ? try granularity.next(granule) : granule
            guard let end else { throw TimeOverflow() }
            
            return (start: try start.adding(granule).adding(from), end: try start.adding(end).adding(to))
            
        case let .cross(offset, other, otherStart, from, to, isToFromEnd):
            let formStart = try start.adding(granule).adding(offset)
            let earliest = try formStart.subtracting(otherStart).subtracting(from)
            guard let crossGranule = try other.ceil(earliest) else { throw TimeOverflow() }
            
            let end = isToFromEnd ? try other.next(crossGranule) : crossGranule
            guard let end else { throw TimeOverflow() }
            
            return (
                start: try otherStart.adding(crossGranule).adding(from),
                end: try otherStart.adding(end).adding(to)
            )
        }
    }
}
