//
//  Commentary.swift
//  Fixture
//

/// A type whose comments the rules read.
struct Commentary {
    // MARK: - Property
    /// The limit a reading stops at: past it a choice is not read, so the answer is
    /// unknown rather than wrong. The reading counts each choice once, and a choice
    /// that two stops share counts once for both. The count is kept per entity and
    /// not per stage, since the stages of one entity are read together, and a line
    /// that crosses branches counts its choices in each branch it is read in, each
    /// branch once.
    let limit = 256
    
    // A count documented with the wrong slashes.
    let five = 5
    /// A count only the type sets.
    private(set) var six = 6
    
    let link = "https://example.com//path" // Previously a number.
    let cited = "AKASHA-1"
    
    // MARK: - Initializer
    // MARK: - Public
    /// Reads the limit, as of 2026-12-05.
    @discardableResult
    func read() -> Int {
        // Why the limit is read here (AKASHA-10, Resource limits).
        let read = limit
        /// Not a declaration a reader documents.
        return read
    }
    
    /// Sets the count to none.
    mutating func reset() {
        six = 0
    }
    
    /// The count negated.
    static prefix func - (operand: Commentary) -> Int {
        -operand.six
    }
    
    // MARK: - Private
}
