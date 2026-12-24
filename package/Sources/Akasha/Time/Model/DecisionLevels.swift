//
//  DecisionLevels.swift
//  Akasha
//

/// The branches of a search something was derived from, each by its level, the number of branches made above it. What
/// is derived holds in every placement that meets those branches, whatever the others are, so a conflict derived from
/// some leaves nothing to find by changing another. Levels past the last one told apart are held as one.
struct DecisionLevels: Hashable, Sendable {
    // MARK: - Property
    private static let last = UInt64.bitWidth - 1
    
    /// Derived from the constraints alone.
    static let none = DecisionLevels(bits: 0)
    /// Taken as derived from every branch made.
    static let all = DecisionLevels(bits: .max)
    
    private var bits: UInt64
    
    // MARK: - Initializer
    /// The branch at `level` alone.
    init(_ level: Int) {
        self.init(bits: 1 << UInt64(min(level, DecisionLevels.last)))
    }
    
    private init(bits: UInt64) {
        self.bits = bits
    }
    
    // MARK: - Public
    /// Whether it may be derived from the branch at `level`.
    func contains(_ level: Int) -> Bool {
        bits & DecisionLevels(level).bits != 0
    }
    
    /// What is derived from either.
    func union(_ other: DecisionLevels) -> DecisionLevels {
        DecisionLevels(bits: bits | other.bits)
    }
    
    mutating func formUnion(_ other: DecisionLevels) {
        bits |= other.bits
    }
    
    /// The levels but `level`, the last branch made; where it is held as one with others, they are kept.
    func removing(_ level: Int) -> DecisionLevels {
        level > DecisionLevels.last ? self : DecisionLevels(bits: bits & ~DecisionLevels(level).bits)
    }
    
    // MARK: - Private
}
