//
//  ReferenceProblem.swift
//  Akasha
//

enum ReferenceProblem: String, CaseIterable {
    // MARK: - Property
    /// No record has the id.
    case absent
    /// The record is not of the type or kind the field requires.
    case mismatch
    
    /// What it means, as help gives it.
    var meaning: String {
        switch self {
        case .absent:
            return "no record has the id"
            
        case .mismatch:
            return "the record is not of the type or kind the field requires, or, for a stage or the from of an "
                + "exists effect, is an event without the start or the stop of the entity it requires"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
