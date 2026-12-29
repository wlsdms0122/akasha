//
//  StageLine.swift
//  Akasha
//

/// The line of a stage's reading where `condition` holds: by branch, the stages whose readings there are on it, and
/// among them, in `past`, the reading's own and those that may come before it, each with where it does. What an entity
/// knows or is at an instant is read over the past, and what comes of a change later over the `whole`.
struct StageLine {
    // MARK: - Property
    let condition: TimeFormula
    let stages: [String?: Set<StageKey>]
    let past: [String?: [StageKey: TimeFormula]]
    
    /// The line read with every stage of it in its past, for what comes after a change of the reading.
    var whole: StageLine {
        StageLine(
            condition: condition,
            stages: stages,
            past: stages.mapValues { $0.reduce(into: [:]) { $0[$1] = .always } }
        )
    }
    
    // MARK: - Initializer
    init(
        condition: TimeFormula,
        stages: [String?: Set<StageKey>],
        past: [String?: [StageKey: TimeFormula]]
    ) {
        self.condition = condition
        self.stages = stages
        self.past = past
    }
    
    // MARK: - Public
    /// Where the line is the reading's and every one of `forms` holds.
    func conjoined(_ forms: [DefinitionalForm]) -> DefinitionalForm {
        forms.reduce(DefinitionalForm(TimeConstraint(formula: condition))) { $0.and($1) }
    }
    
    /// The line as far as it passes through `branches`.
    func read(in branches: [String?]) -> StageLine {
        StageLine(
            condition: condition,
            stages: stages.filter { branches.contains($0.key) },
            past: past.filter { branches.contains($0.key) }
        )
    }
    
    // MARK: - Private
}
