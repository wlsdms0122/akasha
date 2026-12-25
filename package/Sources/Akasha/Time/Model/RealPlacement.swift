//
//  RealPlacement.swift
//  Akasha
//

/// Real instants of some nodes, each as far after node 0 as it gives, node 0 at 0: what the simplex of a
/// `LinearRelaxation` found, so that another over close bounds starts from it, or needs no simplex where it still meets
/// them.
struct RealPlacement {
    // MARK: - Property
    let instants: [Int: DeltaRational]
    
    // MARK: - Initializer
    init(instants: [Int: DeltaRational]) {
        self.instants = instants
    }
    
    // MARK: - Public
    /// Whether it places each node of `links` where every link and every bound of `matrix` between two of them, or
    /// between one and node 0, holds.
    func meets(_ links: [DifferenceLink], in matrix: DistanceMatrix) -> Bool {
        var read: [(node: Int, instant: DeltaRational)] = [(node: 0, instant: .zero)]
        for node in Set(links.flatMap(\.nodes)) where node != 0 {
            guard let instant = instants[node] else { return false }
            
            read.append((node: node, instant: instant))
        }
        guard links.allSatisfy(meets) else { return false }
        
        return read.allSatisfy { from in
            read.allSatisfy { to in
                guard from.node != to.node, let most = matrix.most(from: from.node, to: to.node) else { return true }
                
                return to.instant - from.instant <= most.limit
            }
        }
    }
    
    // MARK: - Private
    private func meets(_ link: DifferenceLink) -> Bool {
        let distance = instant(of: link.to) - instant(of: link.from)
        let difference = distance - (instant(of: link.baseTo) - instant(of: link.baseFrom))
        let isPastLeast = link.range.least.map { .zero - difference <= $0.negated.limit } ?? true
        
        return isPastLeast && (link.range.most.map { difference <= $0.limit } ?? true)
    }
    
    private func instant(of node: Int) -> DeltaRational {
        instants[node] ?? .zero
    }
}
