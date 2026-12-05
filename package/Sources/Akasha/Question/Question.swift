//
//  Question.swift
//  Akasha
//

/// A question of AKASHA-6, read from its input and answered of the world the input was read against.
protocol Question {
    /// Whether it reads only the records and the one world clock, and so answers once in a world with branches
    /// (AKASHA-6, Branches).
    static var isAnsweredOnce: Bool { get }
    /// The form of its input, as its row gives it, for help.
    static var input: String { get }
    /// What its answer holds, in a few words, for help.
    static var answer: String { get }
    
    /// Reads the fields its row gives from `input`, reporting each value at fault there; `nil` where one is.
    init?(_ input: QuestionInput)
    
    /// Its answer in each of `branches`, in their order: the members its row gives. A branch is `nil` in a world
    /// without branches, and for a question answered once where no branch is given.
    func answers(in branches: [String?]) throws(QuestionRefusal) -> [[JSONMember]]
}
