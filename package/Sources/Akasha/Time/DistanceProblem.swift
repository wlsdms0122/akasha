//
//  DistanceProblem.swift
//  Akasha
//

/// How far `to` lies after `from` over the placements of a settled network of the nodes that search reads.
struct DistanceProblem: SearchProblem {
    // MARK: - Property
    private let network: SettledNetwork
    private let from: Int
    private let to: Int
    
    // MARK: - Initializer
    init(network: SettledNetwork, from: Int, to: Int) {
        self.network = network
        self.from = from
        self.to = to
    }
    
    // MARK: - Public
    func solved() -> DistanceRange {
        network.reachedDistance(from: from, to: to)
    }
    
    // MARK: - Private
}
