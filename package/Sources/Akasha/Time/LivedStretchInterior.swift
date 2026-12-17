//
//  LivedStretchInterior.swift
//  Akasha
//

/// The personal origins of the points read inside lived stretches, one node for each point and stretch of a reading,
/// so every reader of a point there reads one personal time. A class, as every reader of one world adds to one table.
final class LivedStretchInterior {
    // MARK: - Property
    private let table: PointTable
    /// By the origin before a stretch in a reading, which names the two, and then by node, the origin of each point
    /// read inside it.
    private var origins: [Int: [Int: Int]] = [:]
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    /// The origin of `node` inside the stretch.
    func origin(of node: Int, inside stretch: LivedStretchOrigins) -> Int {
        if let origin = origins[stretch.before]?[node] {
            return origin
        }
        
        let origin = table.makeNode()
        origins[stretch.before, default: [:]][node] = origin
        
        return origin
    }
    
    // MARK: - Private
}
