//
//  KnowingSupport.swift
//  Akasha
//

/// What the tellings of one teller who has one stage rest on together: a coming to know at or before `instant`, read in
/// that stage, by a telling before `rank` where it is by one (`TellingOrder`).
struct KnowingSupport {
    // MARK: - Property
    let stage: StageKey
    let instant: Int
    let rank: Int
    
    // MARK: - Initializer
    init(stage: StageKey, instant: Int, rank: Int) {
        self.stage = stage
        self.instant = instant
        self.rank = rank
    }
    
    // MARK: - Public
    // MARK: - Private
}
