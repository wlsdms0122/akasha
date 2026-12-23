//
//  SearchMemo.swift
//  Akasha
//

import Synchronization

/// The searches of one network under the limits of the work running now, kept so that a network that several
/// networks share is searched once for that work: each limit a search stopped at is recorded in those limits already.
final class SearchMemo: Sendable {
    // MARK: - Property
    /// What was kept: the limits it ran under, by whether it searched for a witness the networks a search found and the
    /// limit it stopped at, and the outcome.
    private typealias Entry = (
        limits: ResourceLimits?,
        searches: [Bool: (found: FoundNetworks, stop: ResourceLimit?)],
        outcome: SearchOutcome?
    )
    
    private let entry = Mutex<Entry>((limits: nil, searches: [:], outcome: nil))
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// The search for a witness, or for solutions, as `search` runs it the first time it is asked for under `limits`.
    func searched(
        isWitness: Bool,
        under limits: ResourceLimits,
        searching search: () -> (found: FoundNetworks, stop: ResourceLimit?)
    ) -> (found: FoundNetworks, stop: ResourceLimit?) {
        if let kept = kept(under: limits, reading: { $0.searches[isWitness] }) {
            return kept
        }
        
        let searched = search()
        entry.withLock { $0.searches[isWitness] = searched }
        
        return searched
    }
    
    /// The outcome of the search for a witness, as `read` reads it the first time it is asked for under `limits`.
    func outcome(under limits: ResourceLimits, reading read: () -> SearchOutcome) -> SearchOutcome {
        if let kept = kept(under: limits, reading: { $0.outcome }) {
            return kept
        }
        
        let outcome = read()
        entry.withLock { $0.outcome = outcome }
        
        return outcome
    }
    
    // MARK: - Private
    /// What `read` reads of what was kept, once what was kept under other limits is dropped.
    private func kept<Value: Sendable>(
        under limits: ResourceLimits,
        reading read: @Sendable (Entry) -> Value?
    ) -> Value? {
        entry.withLock { entry in
            if entry.limits !== limits {
                entry = (limits: limits, searches: [:], outcome: nil)
            }
            
            return read(entry)
        }
    }
}
