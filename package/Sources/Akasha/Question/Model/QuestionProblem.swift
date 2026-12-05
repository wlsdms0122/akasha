//
//  QuestionProblem.swift
//  Akasha
//

// What is at fault with a value of a question's input (AKASHA-6, Answers).
enum QuestionProblem: String {
    // MARK: - Property
    case missing
    case extra
    case form
    // An id the world does not hold.
    case absent
    // An id of a record of another type, or a `stage` naming an event that holds no start of the entity.
    case mismatch
    // Marks no history can place.
    case time
    case unbounded
    // A `fit` whose stretches this implementation cannot find exactly, which AKASHA-6 gives no answer for yet.
    case undecided
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
