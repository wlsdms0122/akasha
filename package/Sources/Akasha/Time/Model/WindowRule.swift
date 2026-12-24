//
//  WindowRule.swift
//  Akasha
//

/// That a proposition fails at each instant of `window`, read in the stage each of `entities`, which may mean several,
/// means there: it binds the pick at every instant a history reads (`StagePickTable`) and, with the other rules, the
/// one at every other instant (`SharedStageReader`), where its node `truth` is true.
struct WindowRule {
    // MARK: - Property
    let truth: Int
    let entities: Set<String>
    let moment: Moment
    let window: StageWindow
    /// The instants at which the proposition holds with each of `entities` meaning what a choice gives, or no stage,
    /// without the positions a history gives (`PositionBook`); none in a stage of `unplaced`.
    let held: (_ choice: [String: StageMeaning]) -> InstantSet
    /// The stages its own reference may mean in which those instants are not known in world time, as with a lived
    /// stretch, each with where the proposition fails in it at every instant of the window that lies in a set.
    let unplaced: [(key: StageKey, missed: (InstantSet) -> [DefinitionalForm])]
    /// Whether out of world time the proposition is read in one of several stages of its reference, which each history
    /// picks (`OutOfWorldReader`); it fails there otherwise, or is read apart.
    let isPickedOutside: Bool
    /// Where the proposition fails at the instant of a node.
    private let failing: (Int) -> DefinitionalForm
    private let reader: TimeFormReader
    
    /// Where it does not bind.
    var unbound: DefinitionalForm {
        DefinitionalForm(ChoiceTable.truth(of: truth, isNegated: true))
    }
    
    // MARK: - Initializer
    init(
        truth: Int,
        entities: Set<String>,
        moment: Moment,
        window: StageWindow,
        held: @escaping (_ choice: [String: StageMeaning]) -> InstantSet,
        unplaced: [(key: StageKey, missed: (InstantSet) -> [DefinitionalForm])] = [],
        isPickedOutside: Bool = false,
        reader: TimeFormReader,
        failing: @escaping (Int) -> DefinitionalForm
    ) {
        self.truth = truth
        self.entities = entities
        self.moment = moment
        self.window = window
        self.held = held
        self.unplaced = unplaced
        self.isPickedOutside = isPickedOutside
        self.failing = failing
        self.reader = reader
    }
    
    // MARK: - Public
    /// Where it binds nothing at the instant `node`, which its window misses, or the proposition fails there.
    func meeting(_ node: Int) -> DefinitionalForm {
        let instant = StayInterval(from: node, ending: StayEnding(node: node, atoms: []))
        
        return unbound.or(window.misses(instant, reader: reader)).or(failing(node))
    }
    
    // MARK: - Private
}
