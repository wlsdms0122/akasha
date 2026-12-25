//
//  UnrecordedInstant.swift
//  Akasha
//

/// The nodes of the instant, before its first recorded change, at which a history gives in `branch` that an entity came
/// to know or believe something through no recorded way: the instant, whether there is one, and which of the stages
/// read there it may lie in (`StageMap.readings(of:)`) it does, as `ChoiceTable.value(_:at:of:)` names it. It lies in
/// `key` where the entity's lines there part, as each stage then has one of its own (`StageMap.hasPartedLines(of:)`).
struct UnrecordedInstant {
    // MARK: - Property
    let node: Int
    let truth: Int
    let stage: Int
    let key: StageKey?
    let branch: String?
    
    // MARK: - Initializer
    /// An instant of nodes of its own.
    init(in key: StageKey?, branch: String?, table: PointTable) {
        self.init(
            node: table.makeNode(),
            truth: table.makeNode(),
            stage: table.makeNode(),
            key: key,
            branch: branch
        )
    }
    
    init(node: Int, truth: Int, stage: Int, key: StageKey?, branch: String?) {
        self.node = node
        self.truth = truth
        self.stage = stage
        self.key = key
        self.branch = branch
    }
    
    // MARK: - Public
    /// The same instant with each node read as `number` gives it.
    func renumbered(_ number: (Int) -> Int) -> UnrecordedInstant {
        UnrecordedInstant(node: number(node), truth: number(truth), stage: number(stage), key: key, branch: branch)
    }
    
    // MARK: - Private
}
