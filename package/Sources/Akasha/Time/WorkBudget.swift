//
//  WorkBudget.swift
//  Akasha
//

import Synchronization

/// The work one command may spend (AKASHA-10, Search limit). Every bound on the implementation's work derives from the
/// search limit: each is its value under the default search limit grown in proportion to it, rounded up and at least 1,
/// so that the default changes no bound and a larger search limit lowers none. A bound on a number of routes, each of
/// which doubles the ways read, grows so that the ways grow in proportion. The budget records whether any work stopped
/// at a bound.
final class WorkBudget: Sendable {
    // MARK: - Property
    /// The search limit where a command is given none.
    static let defaultSearch = 200_000
    // The budget of the work running now. A command sets its own for all the work it does.
    @TaskLocal static var current = WorkBudget(search: WorkBudget.defaultSearch)
    
    /// The search limit.
    let search: Int
    /// Branches one search for a history visits before it stops.
    let visits: Int
    /// Networks one search for every solution settles before it stops, and the solutions stand for no more.
    let solutions: Int
    /// Alternatives of one time constraint, or choices one reading combines into them, past which it is read as a
    /// condition the atoms cannot state.
    let alternatives: Int
    /// Choices of a stage for each stop past which an entity's lines of stages are not read.
    let stageChoices: Int
    /// Searches with a point held within an interval that one `fit` makes.
    let fitSearches: Int
    /// Routes with `period` serving one pair past which its travel time is not read.
    let periodicRoutes: Int
    /// Rounds of tightening before a network is taken as settled.
    let rounds: Int
    /// Starts a step's bound is carried over.
    let steps: Int
    
    private let cutState = Atomic<Bool>(false)
    
    /// Whether some work stopped at a bound.
    var isCut: Bool {
        cutState.load(ordering: .relaxed)
    }
    
    // MARK: - Initializer
    /// `search` is a positive integer.
    init(search: Int) {
        self.search = search
        self.visits = search
        self.solutions = Self.grown(64, by: search)
        self.alternatives = Self.grown(64, by: search)
        self.stageChoices = Self.grown(256, by: search)
        self.fitSearches = Self.grown(64, by: search)
        // Under the default, 6 routes read up to 2^6 ways.
        let ways = Self.grown(64, by: search)
        self.periodicRoutes = max(1, Int.bitWidth - 1 - ways.leadingZeroBitCount)
        self.rounds = Self.grown(2_000, by: search)
        self.steps = Self.grown(4_096, by: search)
    }
    
    // MARK: - Public
    /// Records that some work stopped at a bound.
    func cut() {
        cutState.store(true, ordering: .relaxed)
    }
    
    /// Whether `count` is at most `limit`; where it is not, records that work stopped at a bound.
    func allows(_ count: Int, upTo limit: Int) -> Bool {
        guard count <= limit else {
            cut()
            
            return false
        }
        
        return true
    }
    
    // MARK: - Private
    /// `bound` grown by `search` over the default search limit, rounded up and at least 1, and `Int.max` past it.
    private static func grown(_ bound: Int, by search: Int) -> Int {
        let (product, isOverflow) = bound.multipliedReportingOverflow(by: search)
        guard !isOverflow else { return Int.max }
        
        return max(1, (product - 1) / defaultSearch + 1)
    }
}
