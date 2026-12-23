//
//  SearchProblem.swift
//  Akasha
//

/// A search as a value: everything its answer depends on but the resource limits it runs under, so that equal problems
/// have equal answers under the same limits.
protocol SearchProblem: Hashable, Sendable {
    associatedtype Answer: Sendable
    
    func solved() -> Answer
}
