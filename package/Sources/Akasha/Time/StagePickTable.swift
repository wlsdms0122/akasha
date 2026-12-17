//
//  StagePickTable.swift
//  Akasha
//

/// The pick node of each reference in an event that may mean more than one stage, by the event and where its record
/// writes the reference, made when first read, so every reading of the reference reads one node. A class, as every
/// reader of one world adds to one table.
final class StagePickTable {
    // MARK: - Property
    private let table: PointTable
    /// By event and then the reference's JSON Pointer in the event's record.
    private var nodes: [String: [String: Int]] = [:]
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    func node(at event: String, field: JSONPointer) -> Int {
        if let node = nodes[event]?[field.text] {
            return node
        }
        
        let node = table.makeNode()
        nodes[event, default: [:]][field.text] = node
        
        return node
    }
    
    // MARK: - Private
}
