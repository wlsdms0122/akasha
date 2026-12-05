//
//  WorldCopy.swift
//  Akasha
//

/// The copy of the world's records a batch is applied to (AKASHA-1, Batches). It knows where each record came from,
/// the batch's last `put` of it, the world's row or an export's file, which is where a reason about it points
/// (AKASHA-1, Refusals; AKASHA-7).
struct WorldCopy {
    // MARK: - Property
    /// A copy of an empty world for an import's batch, which puts the records of an export: a reason about one of them
    /// is at its file in the export, not at its `put` (AKASHA-7, Export and import).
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
    
    /// A world has branches when it holds a branch record (AKASHA-9, The branch record).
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
    
    // Inserts the record, or replaces the one with its id whole, as the `put` at `operation` in `ops`.
    mutating func put(_ record: Record, at operation: Int) {
        let key = Array(record.id.utf8)
        held[key] = record
        puts[key] = operation
    }
    
    // Whether the copy held a record with `id`, which it no longer holds.
    mutating func delete(_ id: String) -> Bool {
        let key = Array(id.utf8)
        guard held.removeValue(forKey: key) != nil else { return false }
        
        puts[key] = nil
        
        return true
    }
    
    /// A reason at the shape stage about the record with `id`, `field` within it: at its last `put` where the batch
    /// put it, or at its file `records/<id>.json` where that batch is an import's, and at its row of the world
    /// otherwise. About no record where `id` is `nil`.
    func reason(
        about id: String?,
        field: String?,
        problem: ShapeProblem,
        branch: ReasonBranch = .unwritten
    ) -> ShapeReason {
        guard let id else { return ShapeReason(file: nil, field: field, problem: problem, branch: branch) }
        guard let operation = puts[Array(id.utf8)] else {
            return ShapeReason(id: id, file: "records/\(id)", field: field, problem: problem, branch: branch)
        }
        guard !isExport else {
            return ShapeReason(id: id, file: "records/\(id).json", field: field, problem: problem, branch: branch)
        }
        
        return ShapeReason(operation: operation, id: id, file: nil, field: field, problem: problem, branch: branch)
    }
    
    // MARK: - Private
}
