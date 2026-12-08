//
//  SearchMemo.swift
//  Akasha
//

/// The searches of one network under the limits of the work running now, kept so that a network that several
/// networks share is searched once for that work: each limit a search stopped at is recorded in those limits already.
final class SearchMemo {
    // MARK: - Property
    /// The limits the searches kept ran under.
    private var limits: ResourceLimits?
    /// By whether it searched for a witness, the networks a search found and the limit it stopped at.
    private var searches: [Bool: (found: FoundNetworks, stop: ResourceLimit?)] = [:]
    private var outcome: SearchOutcome?
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// The search for a witness, or for solutions, as `search` runs it the first time it is asked for under `limits`.
    func searched(
        isWitness: Bool,
        under limits: ResourceLimits,
        searching search: () -> (found: FoundNetworks, stop: ResourceLimit?)
    ) -> (found: FoundNetworks, stop: ResourceLimit?) {
        keep(under: limits)
        if let entry = searches[isWitness] {
            return entry
        }
        
        let entry = search()
        searches[isWitness] = entry
        
        return entry
    }
    
    /// The outcome of the search for a witness, as `read` reads it the first time it is asked for under `limits`.
    func outcome(under limits: ResourceLimits, reading read: () -> SearchOutcome) -> SearchOutcome {
        keep(under: limits)
        if let outcome {
            return outcome
        }
        
        let read = read()
        outcome = read
        
        return read
    }
    
    // MARK: - Private
    /// Drops what was kept under other limits.
    private func keep(under limits: ResourceLimits) {
        guard self.limits !== limits else { return }
        
        self.limits = limits
        searches = [:]
        outcome = nil
    }
}
