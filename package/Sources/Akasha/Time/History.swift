//
//  History.swift
//  Akasha
//

// The histories the records allow (AKASHA-8), as the bounds they leave between points: a solved network for each
// choice of the alternatives the records leave, over which a range is taken whole. Later stages read where a point
// lies and how far one lies after another.
struct History {
    // MARK: - Property
    private let solutions: [DistanceMatrix]
    private let nodes: [TimePoint: Int]
    // The reference calendar, in which ranges are written; a world without one has no bounded range.
    private let reference: CalendarGrid?
    
    // MARK: - Initializer
    init(solutions: [DistanceMatrix], nodes: [TimePoint: Int], reference: CalendarGrid?) {
        self.solutions = solutions
        self.nodes = nodes
        self.reference = reference
    }
    
    // MARK: - Public
    // How far `to` lies after `from`, in granules of the reference calendar's last unit; `nil` where either is not a
    // point of the records.
    func distance(from: TimePoint, to: TimePoint) -> DistanceRange? {
        guard let start = nodes[from], let end = nodes[to] else { return nil }
        
        return distance(fromNode: start, toNode: end)
    }
    
    // Where the point lies, as its distance after instant 0 of the reference calendar.
    func range(of point: TimePoint) -> DistanceRange? {
        guard let node = nodes[point] else { return nil }
        
        return distance(fromNode: 0, toNode: node)
    }
    
    // Its range as AKASHA-8 writes it: `earliest` the granule of the last unit holding the greatest instant no
    // history places it before, `latest` the one holding the least instant none places it after, or the one ending
    // there where none places it at that instant.
    func timeRange(of point: TimePoint) -> TimeRange {
        let range = range(of: point)
        let earliest = range?.least.flatMap { date(holding: $0.value) }
        let latest = range?.most.flatMap { most in
            date(holding: most.isStrict && most.value > Int.min ? most.value - 1 : most.value)
        }
        
        return TimeRange(earliest: earliest, latest: latest)
    }
    
    // MARK: - Private
    private func distance(fromNode start: Int, toNode end: Int) -> DistanceRange? {
        let ranges = solutions.map { $0.distance(from: start, to: end) }
        guard let first = ranges.first else { return nil }
        
        return ranges.dropFirst().reduce(first) { $0.joined(with: $1) }
    }
    
    private func date(holding instant: Int) -> JSONObject? {
        try? reference?.date(holding: instant)
    }
}
