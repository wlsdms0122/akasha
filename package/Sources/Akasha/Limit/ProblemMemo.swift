//
//  ProblemMemo.swift
//  Akasha
//

import Synchronization

/// The answers of the problems solved under one set of resource limits, so that each problem is solved once for that
/// work, however many networks give it.
final class ProblemMemo<Problem: SearchProblem>: Sendable {
    // MARK: - Property
    private let answers = Mutex<[Problem: Problem.Answer]>([:])
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    func answer(to problem: Problem) -> Problem.Answer {
        if let answer = answers.withLock({ $0[problem] }) {
            return answer
        }
        
        let answer = problem.solved()
        answers.withLock { $0[problem] = answer }
        
        return answer
    }
    
    // MARK: - Private
}
