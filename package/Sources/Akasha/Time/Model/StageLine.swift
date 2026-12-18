//
//  StageLine.swift
//  Akasha
//

/// The line of a stage's reading where `condition` holds: by branch, the stages whose readings there are on it.
struct StageLine {
    // MARK: - Property
    let condition: TimeFormula
    let stages: [String?: Set<StageKey>]
    
    // MARK: - Initializer
    init(condition: TimeFormula, stages: [String?: Set<StageKey>]) {
        self.condition = condition
        self.stages = stages
    }
    
    // MARK: - Public
    /// Where the line is the reading's and every one of `forms` holds.
    func conjoined(_ forms: [DefinitionalForm]) -> DefinitionalForm {
        forms.reduce(DefinitionalForm(TimeConstraint(formula: condition))) { $0.and($1) }
    }
    
    // MARK: - Private
}
