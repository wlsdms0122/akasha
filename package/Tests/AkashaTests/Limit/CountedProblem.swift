//
//  CountedProblem.swift
//  AkashaTests
//

import Synchronization
@testable import Akasha

/// A problem whose answer is how many times it was solved, each stopping at the `visits` limit where that is 1.
final class CountedProblem: SearchProblem {
    // MARK: - Property
    private let count = Mutex(0)
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    static func == (problem: CountedProblem, other: CountedProblem) -> Bool {
        problem === other
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
    
    func solved() -> Int {
        _ = ResourceLimits.current.allows(2, within: .visits)
        
        return count.withLock { count in
            count += 1
            
            return count
        }
    }
    
    // MARK: - Private
}
