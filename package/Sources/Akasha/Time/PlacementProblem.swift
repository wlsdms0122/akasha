//
//  PlacementProblem.swift
//  Akasha
//

/// Whether a placement of separate components meets constraints added to them. The components' nodes are numbered one
/// component after another, node 0 being 0 in each, and after them the nodes the constraints alone read.
struct PlacementProblem: SearchProblem {
    // MARK: - Property
    private let nodeCount: Int
    private let components: [ProjectedComponent]
    private let constraints: [TimeConstraint]
    
    // MARK: - Initializer
    init(nodeCount: Int, components: [ProjectedComponent], constraints: [TimeConstraint]) {
        self.nodeCount = nodeCount
        self.components = components
        self.constraints = constraints
    }
    
    // MARK: - Public
    func solved() -> SearchOutcome {
        TimeNetwork(nodeCount: nodeCount, components: components.map(\.network)).adding(constraints).outcome
    }
    
    // MARK: - Private
}
