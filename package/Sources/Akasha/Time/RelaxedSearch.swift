//
//  RelaxedSearch.swift
//  Akasha
//

/// Whether some history of the records meets added constraints, searched over every record's constraints and, where
/// that search stops, over growing parts of the records around the added constraints. Fewer constraints allow more
/// placements, so a part with none left proves the whole has none. Each part adds the records reading a node the
/// records last added, or first the added constraints, read; node 0 is read by nearly every date, so it ties no record
/// to another.
struct RelaxedSearch {
    // MARK: - Property
    private let nodeCount: Int
    /// The constraints of each record.
    private let records: [[TimeConstraint]]
    /// The nodes other than node 0 each record's constraints read.
    private let nodes: [Set<Int>]
    /// The records reading each node other than node 0.
    private let readers: [Int: [Int]]
    /// Every record's constraints, settled once.
    private let network: TimeNetwork
    /// The projections of its components, which the search over every record adds constraints to.
    private let projections: [ComponentProjection?]
    
    // MARK: - Initializer
    init(nodeCount: Int, records: [[TimeConstraint]]) {
        let nodes = records.map { constraints in Set(constraints.flatMap(\.nodes)).subtracting([0]) }
        var readers: [Int: [Int]] = [:]
        for (index, read) in nodes.enumerated() {
            for node in read {
                readers[node, default: []].append(index)
            }
        }
        
        let network = TimeNetwork(nodeCount: nodeCount, constraints: records.flatMap { $0 })
        
        self.nodeCount = nodeCount
        self.records = records
        self.nodes = nodes
        self.readers = readers
        self.network = network
        self.projections = network.projections
    }
    
    // MARK: - Public
    /// The outcome of the search over every record, or, where it stops, `empty` where a part has none left.
    func outcome(adding added: [TimeConstraint]) -> SearchOutcome {
        let read = added.flatMap { $0.nodes + $0.defined }
        let outcome = network.projected(by: projections, onto: read).adding(added).outcome
        guard outcome == .stopped else { return outcome }
        
        var part: Set<Int> = []
        var reached = Set(added.flatMap(\.nodes)).subtracting([0])
        while true {
            let ring = Set(reached.flatMap { readers[$0] ?? [] }).subtracting(part)
            guard !ring.isEmpty, part.count + ring.count < records.count else { return .stopped }
            
            part.formUnion(ring)
            let constraints = part.sorted().flatMap { records[$0] }
            let network = TimeNetwork(nodeCount: nodeCount, constraints: constraints)
            guard network.adding(added).outcome != .empty else { return .empty }
            
            reached = Set(ring.flatMap { nodes[$0] })
        }
    }
    
    // MARK: - Private
}
