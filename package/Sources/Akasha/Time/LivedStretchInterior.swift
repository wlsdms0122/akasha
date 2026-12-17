//
//  LivedStretchInterior.swift
//  Akasha
//

/// The personal origins of the points read inside lived stretches, one node for each point and stretch of a reading,
/// so every reader of a point there reads one personal time. A class, as every reader of one world adds to one table.
final class LivedStretchInterior {
    // MARK: - Property
    private let table: PointTable
    /// By the origin before a stretch in a reading, which names the two, each point read inside it with its origin, in
    /// the order they were first read.
    private var points: [Int: [(node: Int, origin: Int)]] = [:]
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    /// The origin of `node` inside the stretch, and the points first read inside it before `node`, each with its
    /// origin.
    func origin(
        of node: Int,
        inside stretch: LivedStretchOrigins
    ) -> (origin: Int, earlier: [(node: Int, origin: Int)]) {
        let read = points[stretch.before] ?? []
        if let index = read.firstIndex(where: { $0.node == node }) {
            return (origin: read[index].origin, earlier: Array(read[..<index]))
        }
        
        let origin = table.makeNode()
        points[stretch.before, default: []].append((node: node, origin: origin))
        
        return (origin: origin, earlier: read)
    }
    
    /// The origin of `node` inside the stretch where a reader has read it there; `nil` where none has.
    func read(_ node: Int, inside stretch: LivedStretchOrigins) -> Int? {
        points[stretch.before]?.first { $0.node == node }?.origin
    }
    
    // MARK: - Private
}
