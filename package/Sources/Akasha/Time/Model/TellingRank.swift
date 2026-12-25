//
//  TellingRank.swift
//  Akasha
//

/// The place of a telling in the order a history tells in: a telling comes after another where its `node` lies after
/// the other's. `support` is what it rests on with every other telling of its teller; `nil` where each rests on its
/// own.
struct TellingRank {
    // MARK: - Property
    let node: Int
    let support: KnowingSupport?
    
    // MARK: - Initializer
    init(node: Int, support: KnowingSupport?) {
        self.node = node
        self.support = support
    }
    
    // MARK: - Public
    // MARK: - Private
}
