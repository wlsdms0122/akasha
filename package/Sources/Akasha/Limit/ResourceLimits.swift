//
//  ResourceLimits.swift
//  Akasha
//

import Synchronization

/// The resource limits one command works under: the value of each limit, the limits some work stopped at, which the
/// command's output names as `limits_reached`, and the answers of the searches run under them, as a search's answer
/// depends on them.
final class ResourceLimits: Sendable {
    // MARK: - Property
    // The limits of the work running now. A command sets its own for all the work it does.
    @TaskLocal static var current = ResourceLimits()
    
    private let values: [ResourceLimit: Int]
    private let hits = Mutex<Set<ResourceLimit>>([])
    /// By the type of the problems, the `ProblemMemo` of those solved.
    private let memos = Mutex<[ObjectIdentifier: any Sendable]>([:])
    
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
    /// The same limits, with no work stopped at any of them and no search answered yet.
    var renewed: ResourceLimits {
        ResourceLimits(values)
    }
    
    /// The same limits, with `limit` at `value` where it is higher, and with no work stopped at any of them yet.
    func lowering(_ limit: ResourceLimit, to value: Int) -> ResourceLimits {
        ResourceLimits(values.merging([limit: min(self[limit], max(value, 1))]) { $1 })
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
    
    /// The answer of `problem` under these limits, which are the current ones: solved the first time it is asked for,
    /// when each limit its search stops at is recorded.
    func answer<Problem: SearchProblem>(to problem: Problem) -> Problem.Answer {
        let memo = memos.withLock { memos in
            let key = ObjectIdentifier(Problem.self)
            if let memo = memos[key] as? ProblemMemo<Problem> {
                return memo
            }
            
            let memo = ProblemMemo<Problem>()
            memos[key] = memo
            
            return memo
        }
        
        return memo.answer(to: problem)
    }
    
    /// What `work` gives. Where `isExact` says it is what the work done in full gives, no limit it stopped at counts.
    func disregarding<Result>(where isExact: (Result) -> Bool, _ work: () -> Result) -> Result {
        let before = hits.withLock { $0 }
        let result = work()
        if isExact(result) {
            hits.withLock { $0 = before }
        }
        
        return result
    }
    
    /// Records that work stopped at each of `limits`.
    func record(_ limits: [ResourceLimit]) {
        hits.withLock { $0.formUnion(limits) }
    }
    
    // MARK: - Private
}
