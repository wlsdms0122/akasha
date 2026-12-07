//
//  WorldHistory.swift
//  Akasha
//

/// A world and the histories its records allow, with the truth of propositions over them, which questions, the checks
/// phase and the impact of a batch read. The histories are found by the time phase once, before any of them is read:
/// at once for a world held to the phases, and only for a question that reads them for a world as stored, which passed
/// the phases when its last batch was accepted. Its copies share what is found.
final class WorldHistory {
    // MARK: - Property
    let canon: Canon
    
    /// The histories the records allow, once found.
    var history: History {
        found.history
    }
    
    /// The truth of propositions over the histories, once found.
    var supervaluation: Supervaluation {
        found.supervaluation
    }
    
    /// The ids of its events, in ascending code point order.
    var events: [String] {
        canon.records.filter { $0.event != nil }.map(\.id)
    }
    
    private var histories: (history: History, supervaluation: Supervaluation)?
    
    private var found: (history: History, supervaluation: Supervaluation) {
        guard let histories else { preconditionFailure("the histories of a world are read before they are found") }
        
        return histories
    }
    
    // MARK: - Initializer
    /// The world of `canon`, whose histories are found where `find` is called.
    init(canon: Canon) {
        self.canon = canon
    }
    
    /// The world of `canon` with its histories found already.
    init(canon: Canon, history: History, supervaluation: Supervaluation) {
        self.canon = canon
        self.histories = (history: history, supervaluation: supervaluation)
    }
    
    // MARK: - Public
    /// Finds the histories where they are not found yet, under the current resource limits; refuses where the records
    /// allow none.
    func find() throws(PhaseRefusal<TimeReason>) {
        guard histories == nil else { return }
        
        let phase = TimePhase(canon: canon)
        histories = (history: try phase.history(), supervaluation: phase.supervaluation())
    }
    
    /// Whether it is read in `branch` of a comparison with another world: a world without branches is read as holding
    /// each branch of the other, every record in each, and `nil` is the one branch where neither has branches.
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
