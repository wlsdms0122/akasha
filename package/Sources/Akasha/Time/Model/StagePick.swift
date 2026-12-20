//
//  StagePick.swift
//  Akasha
//

/// The stage a reference means in a history, among `stages`, the ones it may mean. Where it may mean more than one
/// and is read more than once, `node`'s distance after node 0 names it: the i-th of `stages` after i - 1 and at most
/// i, so every reading reads one stage. A reference read once, as a proposition's, has no node: its one reading may
/// read any of them.
struct StagePick: Equatable {
    // MARK: - Property
    let stages: [StageKey]
    let node: Int?
    
    // MARK: - Initializer
    init(stages: [StageKey], node: Int?) {
        self.stages = stages
        self.node = node
    }
    
    // MARK: - Public
    /// Where the reference means the stage: none where it may mean that stage alone.
    func picking(_ key: StageKey) -> [TimeAtom] {
        guard let node, let index = stages.firstIndex(of: key) else { return [] }
        
        return [
            .difference(from: 0, to: node, most: Bound(BigInteger(index + 1))),
            .difference(from: node, to: 0, most: Bound(BigInteger(-index), isStrict: true))
        ]
    }
    
    /// Where the reference means another stage than `key`, one alternative for each; none where it may mean `key`
    /// alone.
    func missing(_ key: StageKey) -> [[TimeAtom]] {
        stages.filter { $0 != key }.map { picking($0) }
    }
    
    // MARK: - Private
}
