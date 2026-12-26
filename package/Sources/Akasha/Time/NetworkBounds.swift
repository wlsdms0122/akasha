//
//  NetworkBounds.swift
//  Akasha
//

/// The bounds between any two nodes of a network of components, each closed within its own (`ComponentProjection`): two
/// nodes of different components are tied through node 0 alone, which every one holds.
struct NetworkBounds: DistanceBounds {
    // MARK: - Property
    private let nodes: ComponentNodes
    /// The projection of each component; `nil` for one that leaves no placement.
    private let projections: [ComponentProjection?]
    
    // MARK: - Initializer
    init(nodes: ComponentNodes, projections: [ComponentProjection?]) {
        self.nodes = nodes
        self.projections = projections
    }
    
    // MARK: - Public
    func most(from: Int, to: Int) -> Bound? {
        guard from != to else { return Bound(0) }
        
        let (start, end) = (nodes.place(of: from), nodes.place(of: to))
        if let start, let end, start.component == end.component {
            return projections[start.component]?.most(from: start.node, to: end.node)
        }
        
        let back = from == 0 ? Bound(0) : start.flatMap { projections[$0.component]?.most(from: $0.node, to: 0) }
        let on = to == 0 ? Bound(0) : end.flatMap { projections[$0.component]?.most(from: 0, to: $0.node) }
        guard let back, let on else { return nil }
        
        return back.adding(on)
    }
    
    // MARK: - Private
}
