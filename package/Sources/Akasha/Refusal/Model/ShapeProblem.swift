//
//  ShapeProblem.swift
//  Akasha
//

enum ShapeProblem: String, CaseIterable {
    // MARK: - Property
    case missing
    case extra
    case form
    case absent
    case count
    case cycle
    case locked
    case version
    
    /// What it means, as help gives it.
    var meaning: String {
        switch self {
        case .missing:
            return "a required field, or a table, column or file a world or an export must hold, is absent"
            
        case .extra:
            return "a field, or a column of a world, its form does not give"
            
        case .form:
            return "a value not of its field's form"
            
        case .absent:
            return "a delete of an id the world does not hold"
            
        case .count:
            return "the world holds more or fewer of something than a rule allows, one reason per record that takes "
                + "part"
            
        case .cycle:
            return "a field forms a cycle between records, one reason per record in it"
            
        case .locked:
            return "another command holds the world's write lock"
            
        case .version:
            return "the world or the export is of a later version than this implementation"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
