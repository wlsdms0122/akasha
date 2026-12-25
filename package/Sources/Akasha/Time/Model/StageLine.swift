//
//  StageLine.swift
//  Akasha
//

/// The line of a stage's reading where `condition` holds: by branch, the stages whose readings there are on it, and
/// among them, in `past`, the reading's own and those before it. The two are one where the entity's stages are all on
/// one line.
struct StageLine {
    // MARK: - Property
    let condition: TimeFormula
    let stages: [String?: Set<StageKey>]
    let past: [String?: Set<StageKey>]
    
    // MARK: - Initializer
    init(condition: TimeFormula, stages: [String?: Set<StageKey>], past: [String?: Set<StageKey>]) {
        self.condition = condition
        self.stages = stages
        self.past = past
    }
    
    // MARK: - Public
    /// Where the line is the reading's and every one of `forms` holds.
    func conjoined(_ forms: [DefinitionalForm]) -> DefinitionalForm {
        forms.reduce(DefinitionalForm(TimeConstraint(formula: condition))) { $0.and($1) }
    }
    
    // MARK: - Private
}
