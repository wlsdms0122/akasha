//
//  RelaxedSearch.swift
//  Akasha
//

/// Whether some history of the records meets added constraints, searched first over every record's constraints and,
/// where that search is cut, over growing parts of the records around the added constraints (AKASHA-2, Truth). Fewer
/// constraints allow more placements, never fewer, so a part with none left proves the whole has none; a placement
/// found over a part proves nothing, so a part is searched only for none.
///
/// The first part holds the records whose constraints read a node the added constraints read, and each next part adds
/// the records that read a node of a record the part before it added. Node 0, instant 0 of the reference calendar, is
/// read by nearly every date, so it ties no record to another. The parts stop growing where no record is added or the
/// part would hold every record, as the search over every record was cut already.
struct RelaxedSearch {
    // MARK: - Property
    private let nodeCount: Int
    private let visitLimit: Int
    /// The constraints of each record.
    private let records: [[TimeConstraint]]
    /// The nodes other than node 0 each record's constraints read.
    private let nodes: [Set<Int>]
    /// The records reading each node other than node 0.
    private let readers: [Int: [Int]]
    /// Every record's constraints, settled once.
    private let network: TimeNetwork
    
    // MARK: - Initializer
    init(nodeCount: Int, records: [[TimeConstraint]], visitLimit: Int = TimeNetwork.visitLimit) {
        let nodes = records.map { constraints in Set(constraints.flatMap(\.nodes)).subtracting([0]) }
        var readers: [Int: [Int]] = [:]
        for (index, read) in nodes.enumerated() {
            for node in read {
                readers[node, default: []].append(index)
            }
        }
        
        self.nodeCount = nodeCount
        self.visitLimit = visitLimit
        self.records = records
        self.nodes = nodes
        self.readers = readers
        self.network = TimeNetwork(nodeCount: nodeCount, constraints: records.flatMap { $0 }, visitLimit: visitLimit)
    }
    
    // MARK: - Public
    /// The outcome of the search over every record, or, where it is cut, `empty` where a part has none left.
    func outcome(adding added: [TimeConstraint]) -> SearchOutcome {
        let outcome = network.adding(added).outcome
        guard outcome == .cut else { return outcome }
        
        var part: Set<Int> = []
        var reached = Set(added.flatMap(\.nodes)).subtracting([0])
        while true {
            let ring = Set(reached.flatMap { readers[$0] ?? [] }).subtracting(part)
            guard !ring.isEmpty, part.count + ring.count < records.count else { return .cut }
            
            part.formUnion(ring)
            let constraints = part.sorted().flatMap { records[$0] }
            let network = TimeNetwork(nodeCount: nodeCount, constraints: constraints, visitLimit: visitLimit)
            guard network.adding(added).outcome != .empty else { return .empty }
            
            reached = Set(ring.flatMap { nodes[$0] })
        }
    }
    
    // MARK: - Private
}
