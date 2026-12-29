//
//  RelaxedSearch.swift
//  Akasha
//

/// Whether some history of the records meets added constraints, searched over every record's constraints and, where
/// that search stops, over growing parts of the records around those of the question. Fewer constraints allow more
/// placements, so a part with none left proves the whole has none. Each part adds the records reading a node the
/// records last added, or first the question's constraints, read; node 0 is read by nearly every date, so it ties no
/// record to another. What is added for one record is in the parts that record is in.
struct RelaxedSearch {
    // MARK: - Property
    private let nodeCount: Int
    private let records: [RecordTime]
    /// Every record's constraints, settled once.
    private let network: TimeNetwork
    /// The projections of its components, which the search over every record adds constraints to.
    private let projections: [ComponentProjection?]
    
    // MARK: - Initializer
    /// With `leftOut`, records of which the search over every record holds the `invariants` alone.
    init(nodeCount: Int, records: [RecordTime], leftOut: [RecordTime] = []) {
        let constraints = records.flatMap(\.constraints) + leftOut.flatMap(\.invariants)
        let network = TimeNetwork(nodeCount: nodeCount, constraints: constraints)
        
        self.nodeCount = nodeCount
        self.records = records
        self.network = network
        self.projections = network.projections
    }
    
    // MARK: - Public
    /// The outcome of the search over every record, or, where it stops, `empty` where a part has none left. `added`
    /// holds the constraints added for each record, those for any other left out, and at `nil` the question's.
    func outcome(adding added: [String?: [TimeConstraint]]) -> SearchOutcome {
        let outcome = witness(adding: added)
        guard outcome == .stopped else { return outcome }
        
        let records = records.map { $0.constraints + (added[$0.id] ?? []) }
        let nodes = records.map(Self.nodes)
        let question = added[nil] ?? []
        var part: Set<Int> = []
        var reached = Self.nodes(of: question)
        while true {
            let ring = nodes.indices.filter { !part.contains($0) && !nodes[$0].isDisjoint(with: reached) }
            guard !ring.isEmpty, part.count + ring.count < records.count else { return .stopped }
            
            part.formUnion(ring)
            let constraints = part.sorted().flatMap { records[$0] }
            let network = TimeNetwork(nodeCount: nodeCount, constraints: constraints)
            guard network.adding(question).outcome != .empty else { return .empty }
            
            reached = Set(ring.flatMap { nodes[$0] })
        }
    }
    
    /// The outcome of the search over every record alone, for a search that is after a placement, as no part has one.
    func witness(adding added: [String?: [TimeConstraint]]) -> SearchOutcome {
        let constraints = records.flatMap { added[$0.id] ?? [] }
        
        return network.outcome(adding: (added[nil] ?? []) + constraints, by: projections)
    }
    
    /// Whether the search over every record leaves no placement that meets the constraints. Most are ruled out by the
    /// bounds between the nodes one of them reads, as two dates are, and need no search.
    func rulesOut(_ constraints: [TimeConstraint]) -> Bool {
        let bounds = network.bounds(by: projections)
        guard constraints.allSatisfy({ ComponentNetwork.isAllowed($0.formula, in: bounds) }) else { return true }
        
        return outcome(adding: [nil: constraints]) == .empty
    }
    
    // MARK: - Private
    /// The nodes other than node 0 the constraints read.
    private static func nodes(of constraints: [TimeConstraint]) -> Set<Int> {
        Set(constraints.flatMap(\.nodes)).subtracting([0])
    }
}
