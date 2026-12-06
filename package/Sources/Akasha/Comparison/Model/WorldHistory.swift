//
//  WorldHistory.swift
//  Akasha
//

/// A world that passes the time stage: its canon, the histories its records allow, and the truth of propositions over
/// them, which the checks stage and the impact of a batch read.
struct WorldHistory {
    // MARK: - Property
    let canon: Canon
    let history: History
    let supervaluation: Supervaluation
    /// The branches each search for a history visits before it stops, which every search a question makes of it takes
    /// too (AKASHA-10, Search limit).
    let visitLimit: Int
    
    /// The ids of its events, in ascending code point order.
    var events: [String] {
        canon.records.filter { $0.event != nil }.map(\.id)
    }
    
    // MARK: - Initializer
    init(canon: Canon, history: History, supervaluation: Supervaluation, visitLimit: Int) {
        self.canon = canon
        self.history = history
        self.supervaluation = supervaluation
        self.visitLimit = visitLimit
    }
    
    // MARK: - Public
    /// Whether it is read in `branch` of a comparison with another world (AKASHA-1, Acceptance): a world without
    /// branches is read as holding each branch of the other, every record in each, and `nil` is the one branch where
    /// neither has branches.
    func isRead(in branch: String?) -> Bool {
        guard let branch, !canon.branches.isEmpty else { return true }
        
        return canon.branches.contains(branch)
    }
    
    /// Its own branch that `branch` of a comparison is read in: `nil`, its one branch, in a world without branches.
    func ownBranch(_ branch: String?) -> String? {
        canon.branches.isEmpty ? nil : branch
    }
    
    // MARK: - Private
}
