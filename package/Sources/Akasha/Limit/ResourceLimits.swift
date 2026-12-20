//
//  ResourceLimits.swift
//  Akasha
//

import Synchronization

/// The resource limits one command works under: the value of each limit, and the limits some work stopped at, which the
/// command's output names as `limits_reached`.
final class ResourceLimits: Sendable {
    // MARK: - Property
    // The limits of the work running now. A command sets its own for all the work it does.
    @TaskLocal static var current = ResourceLimits()
    
    private let values: [ResourceLimit: Int]
    private let hits = Mutex<Set<ResourceLimit>>([])
    
    /// The limits some work stopped at, in ascending order of their names; empty where no work stopped.
    var reached: [ResourceLimit] {
        hits.withLock { $0.sorted() }
    }
    
    // MARK: - Initializer
    /// Each limit `values` sets at its value there, a positive integer, and every other at its default.
    init(_ values: [ResourceLimit: Int] = [:]) {
        self.values = values
    }
    
    // MARK: - Public
    /// The same limits, with no work stopped at any of them yet.
    var renewed: ResourceLimits {
        ResourceLimits(values)
    }
    
    /// The value of `limit`.
    subscript(_ limit: ResourceLimit) -> Int {
        values[limit] ?? limit.defaultValue
    }
    
    /// Whether `count` is at most the value of `limit`; where it is not, records that work stopped at `limit`.
    func allows(_ count: Int, within limit: ResourceLimit) -> Bool {
        allows(BigInteger(count), within: limit)
    }
    
    func allows(_ count: BigInteger, within limit: ResourceLimit) -> Bool {
        guard count <= BigInteger(self[limit]) else {
            hits.withLock { _ = $0.insert(limit) }
            
            return false
        }
        
        return true
    }
    
    /// Records that work stopped at each of `limits`.
    func record(_ limits: [ResourceLimit]) {
        hits.withLock { $0.formUnion(limits) }
    }
    
    // MARK: - Private
}
