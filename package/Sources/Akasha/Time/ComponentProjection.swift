//
//  ComponentProjection.swift
//  Akasha
//

/// A component's network projected onto fewer nodes: node 0, those its choices and its atoms but differences read, and
/// those asked for. The bounds between any nodes of a settled network are closed, so values of those nodes that meet
/// the bounds between them extend to every node, and constraints that read those nodes alone leave a placement of the
/// projection exactly where they leave one of the network.
struct ComponentProjection: DistanceBounds {
    // MARK: - Property
    /// The nodes of the network every projection of it holds, node 0 first.
    private let core: [Int]
    /// The bounds of the network.
    private let matrix: DistanceMatrix
    /// The network projected onto `core`.
    private let network: ComponentNetwork
    
    // MARK: - Initializer
    /// `nil` where the network's atoms outside every disjunction leave no placement.
    init?(of network: ComponentNetwork) {
        let core = network.heldNodes
        guard let matrix = network.root?.matrix, let projected = network.projected(onto: core) else { return nil }
        
        self.core = core
        self.matrix = matrix
        self.network = projected
    }
    
    // MARK: - Public
    /// The most the network's node `to` lies after its node `from`.
    func most(from: Int, to: Int) -> Bound? {
        matrix.most(from: from, to: to)
    }
    
    /// The network projected onto the nodes every projection holds and `nodes`, and its nodes by their number there.
    func component(onto nodes: [Int]) -> (nodes: [Int], component: ProjectedComponent) {
        let read = Set(nodes).subtracting(core).sorted()
        guard !read.isEmpty else { return (nodes: core, component: ProjectedComponent(core: network)) }
        
        let border = matrix.border(of: read, around: core)
        
        return (nodes: core + read, component: ProjectedComponent(core: network, border: border))
    }
    
    // MARK: - Private
}
