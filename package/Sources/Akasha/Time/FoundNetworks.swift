//
//  FoundNetworks.swift
//  Akasha
//

/// The networks a search finds: each held in full, or, where the search gives its start, as the cells it changed over
/// the start's bounds, so that the many a search for solutions may find hold little more than the start.
struct FoundNetworks {
    // MARK: - Property
    /// The bounds the search began recording from; `nil` where each network is held in full.
    private let start: DistanceMatrix?
    /// Each network found, holding the start's bounds where its changes are held.
    private var networks: [SettledNetwork]
    /// The cells each network found changed over the start's bounds; `nil` where it is held in full.
    private var changes: [MatrixChanges?]
    
    var count: Int {
        networks.count
    }
    
    var isEmpty: Bool {
        networks.isEmpty
    }
    
    /// Each network found, in full.
    var all: [SettledNetwork] {
        networks.indices.map(network(at:))
    }
    
    // MARK: - Initializer
    init(start: DistanceMatrix?) {
        self.start = start
        self.networks = []
        self.changes = []
    }
    
    // MARK: - Public
    /// Whether some network found, built in full one at a time, meets `predicate`.
    func contains(where predicate: (SettledNetwork) -> Bool) -> Bool {
        networks.indices.contains { predicate(network(at: $0)) }
    }
    
    /// Whether some network found rounds as `network` does and bounds the distance between every two of `nodes`, in
    /// ascending order, as it does.
    func contains(bounding nodes: [Int], as network: SettledNetwork) -> Bool {
        networks.indices.contains { index in
            guard networks[index].isRounded(like: network) else { return false }
            guard let start, let changed = changes[index] else {
                return networks[index].matrix.isBounding(nodes, as: network.matrix)
            }
            
            return network.matrix.isBounding(nodes, as: changed, over: start)
        }
    }
    
    /// Adds the network, as its changes where the start is given and it records them since.
    mutating func append(_ network: SettledNetwork) {
        guard let start, let changed = network.matrix.changedCells else {
            networks.append(network.unrecorded)
            changes.append(nil)
            return
        }
        
        networks.append(network.holding(start))
        changes.append(changed)
    }
    
    // MARK: - Private
    private func network(at index: Int) -> SettledNetwork {
        guard let start, let changed = changes[index] else { return networks[index] }
        
        return networks[index].holding(start.applying(changed))
    }
}
