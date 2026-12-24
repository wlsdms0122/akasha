//
//  WorldCopy.swift
//  Akasha
//

/// The copy of the world's records a batch is applied to. It knows where each record came from, the batch's last `put`
/// of it, the world's row or an export's file, which is where a reason about it points.
struct WorldCopy {
    // MARK: - Property
    /// A copy of an empty world for an import's batch, which puts the records of an export: a reason about one of them
    /// is at its file in the export, not at its `put`.
    static var export: WorldCopy {
        WorldCopy(original: [:], isExport: true)
    }
    
    /// Keyed by the UTF-8 of the id, since ids are equal by their code points and Swift's strings by canonical
    /// equivalence.
    private let original: [[UInt8]: Record]
    private var held: [[UInt8]: Record]
    /// The index in `ops` of the last `put` of each record the batch put.
    private var puts: [[UInt8]: Int] = [:]
    private let isExport: Bool
    /// The records the batch puts without an `id` that is a string, each with the index in `ops` of its `put`, which
    /// the shape phase holds to their forms.
    private(set) var unplaced: [(object: JSONObject, operation: Int)] = []
    
    /// In ascending code point order of their ids.
    var records: [Record] {
        held.keys.sorted { $0.lexicographicallyPrecedes($1) }.compactMap { held[$0] }
    }
    
    /// The impact's `records` part: every id held on one side only, or whose records are not equal, in ascending code
    /// point order.
    var changes: [RecordChange] {
        Set(original.keys).union(held.keys).sorted { $0.lexicographicallyPrecedes($1) }.compactMap { key in
            RecordChange(id: String(decoding: key, as: UTF8.self), old: original[key], new: held[key])
        }
    }
    
    /// A world has branches when it holds a branch record.
    var hasBranches: Bool {
        held.values.contains { $0.type == "branch" }
    }
    
    // MARK: - Initializer
    /// A copy of the world's records.
    init(records: [Record]) {
        let keyed = Dictionary(records.map { (Array($0.id.utf8), $0) }) { _, last in last }
        
        self.init(original: keyed, isExport: false)
    }
    
    private init(original: [[UInt8]: Record], isExport: Bool) {
        self.original = original
        self.held = original
        self.isExport = isExport
    }
    
    // MARK: - Public
    func record(_ id: String) -> Record? {
        held[Array(id.utf8)]
    }
    
    /// Inserts the record, or replaces the one with its id whole, as the `put` at `operation` in `ops`.
    mutating func put(_ record: Record, at operation: Int) {
        let key = Array(record.id.utf8)
        held[key] = record
        puts[key] = operation
    }
    
    /// Keeps a record without an `id` that is a string, as the `put` at `operation` in `ops`.
    mutating func put(unplaced object: JSONObject, at operation: Int) {
        unplaced.append((object: object, operation: operation))
    }
    
    /// Whether the copy held a record with `id`, which it no longer holds.
    mutating func delete(_ id: String) -> Bool {
        let key = Array(id.utf8)
        guard held.removeValue(forKey: key) != nil else { return false }
        
        puts[key] = nil
        
        return true
    }
    
    /// A reason at the shape phase about the record with `id`, `field` within it: at its last `put` where the batch
    /// put it, or at its file `records/<id>.json` where that batch is an import's, and at its row of the world
    /// otherwise.
    func reason(
        about id: String,
        field: String,
        problem: ShapeProblem,
        branch: ReasonBranch = .unwritten
    ) -> ShapeReason {
        guard let operation = puts[Array(id.utf8)] else {
            return ShapeReason(id: id, file: "records/\(id)", field: field, problem: problem, branch: branch)
        }
        guard !isExport else {
            return ShapeReason(id: id, file: "records/\(id).json", field: field, problem: problem, branch: branch)
        }
        
        return ShapeReason(operation: operation, id: id, file: nil, field: field, problem: problem, branch: branch)
    }
    
    /// A reason at the shape phase about the record at `place`, `field` within it.
    func reason(at place: RecordPlace, field: JSONPointer, problem: ShapeProblem) -> ShapeReason {
        switch place {
        case let .copy(id):
            return reason(about: id, field: field.text, problem: problem)
            
        case let .operation(index):
            return ShapeReason(operation: index, file: nil, field: "/record" + field.text, problem: problem)
        }
    }
    
    // MARK: - Private
}
