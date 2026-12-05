//
//  UnitCount.swift
//  Akasha
//

/// A unit's `per`: how many of it one granule of the unit before it holds, one count for every parent or one for each
/// parent by its number inside its own parent (AKASHA-3, The calendar record).
enum UnitCount: Equatable {
    // MARK: - Property
    case constant(Int)
    /// Entry i is the count in the parent numbered the parent unit's `first` + i.
    case byParent([Int])
    
    var smallest: Int {
        switch self {
        case let .constant(count):
            return count
            
        case let .byParent(counts):
            return counts.min() ?? 0
        }
    }
    
    var largest: Int {
        switch self {
        case let .constant(count):
            return count
            
        case let .byParent(counts):
            return counts.max() ?? 0
        }
    }
    
    // MARK: - Initializer
    /// A positive integer, or a non-empty array of them.
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        guard case .array = field.value else {
            guard let count = reader.positiveInteger(field) else { return nil }
            
            self = .constant(count)
            return
        }
        guard let elements = reader.array(field), !elements.isEmpty else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let counts = elements.compactMap { reader.positiveInteger($0) }
        guard counts.count == elements.count else { return nil }
        
        self = .byParent(counts)
    }
    
    // MARK: - Public
    /// The count in the parent at `position` from 0; where the parent is not known, the largest it can hold.
    func count(at position: Int?) -> Int {
        guard case let .byParent(counts) = self, let position, counts.indices.contains(position) else {
            return largest
        }
        
        return counts[position]
    }
    
    // MARK: - Private
}
