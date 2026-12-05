//
//  PointTable.swift
//  Akasha
//

/// The nodes of a network: node 0 is instant 0 of the reference calendar, each point has one, and each form may add
/// nodes of its own for the instants it leans on. A class, as every reader of one world's records adds to one table.
final class PointTable {
    // MARK: - Property
    private(set) var count = 1
    private(set) var nodes: [TimePoint: Int] = [:]
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    func node(_ point: TimePoint) -> Int {
        if let node = nodes[point] {
            return node
        }
        
        let node = makeNode()
        nodes[point] = node
        
        return node
    }
    
    func makeNode() -> Int {
        count += 1
        
        return count - 1
    }
    
    // MARK: - Private
}
