//
//  ComponentNodes.swift
//  Akasha
//

/// The nodes of each component of a network, numbered within it, node 0 being 0 in every one. A node no constraint
/// reads lies in none.
struct ComponentNodes {
    // MARK: - Property
    let nodeCount: Int
    /// For each component, its nodes by their number within it, node 0 first.
    let members: [[Int]]
    /// For each node, its component and its number there; `nil` for node 0 and a node in none.
    private let places: [(component: Int, node: Int)?]
    
    // MARK: - Initializer
    init(members: [[Int]], nodeCount: Int) {
        var places = [(component: Int, node: Int)?](repeating: nil, count: nodeCount)
        for (component, nodes) in members.enumerated() {
            for (number, node) in nodes.enumerated() where node != 0 {
                places[node] = (component: component, node: number)
            }
        }
        
        self.nodeCount = nodeCount
        self.members = members
        self.places = places
    }
    
    // MARK: - Public
    /// The node's component and its number there; `nil` for node 0 and a node in none.
    func place(of node: Int) -> (component: Int, node: Int)? {
        node < places.count ? places[node] : nil
    }
    
    /// The components that hold any of `nodes`, in ascending order.
    func components(holding nodes: [Int]) -> [Int] {
        Set(nodes.compactMap { place(of: $0)?.component }).sorted()
    }
    
    /// The number of each node of the component there, node 0 included.
    func numbers(in component: Int) -> [Int: Int] {
        Dictionary(uniqueKeysWithValues: members[component].enumerated().map { ($0.element, $0.offset) })
    }
    
    // MARK: - Private
}
