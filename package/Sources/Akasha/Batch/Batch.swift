//
//  Batch.swift
//  Akasha
//

/// A batch as read (AKASHA-1, Batches). A batch with any reason is refused whole, so where it is not of its form,
/// what is not is left out: an operation that cannot be applied, and a rationale that is not a string, read as empty.
struct Batch {
    // MARK: - Property
    let rationale: String
    /// In order.
    let operations: [Operation]
    
    /// The ids of the records it puts.
    var puts: Set<String> {
        Set(operations.compactMap { operation in
            guard case let .put(record, _) = operation else { return nil }
            
            return record.id
        })
    }
    
    // MARK: - Initializer
    init(rationale: String, operations: [Operation]) {
        self.rationale = rationale
        self.operations = operations
    }
    
    // MARK: - Public
    /// Applies the operations in order to `copy`, with a reason for each `delete` of an id the copy does not hold at
    /// that point.
    func apply(to copy: inout WorldCopy) -> [ShapeReason] {
        var reasons: [ShapeReason] = []
        for operation in operations {
            switch operation {
            case let .put(record, index):
                copy.put(record, at: index)
                
            case let .delete(id, index):
                if !copy.delete(id) {
                    reasons.append(ShapeReason(operation: index, id: id, file: nil, field: "/id", problem: .absent))
                }
            }
        }
        
        return reasons
    }
    
    // MARK: - Private
}
