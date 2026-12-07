//
//  Question.swift
//  Akasha
//

/// A question `ask` answers, read from its input and answered of the world the input was read against.
protocol Question {
    /// Whether it reads only the records and the one world clock, and so answers once in a world with branches.
    static var isAnsweredOnce: Bool { get }
    /// The form of its input, as its row gives it, for help.
    static var input: String { get }
    /// The form of its answer, as its row gives it, for help.
    static var answer: String { get }
    /// For help, a line for each field of its answer that Akasha writes: its name and what it holds, a field inside
    /// another indented by two more spaces than it. A value the author gives is described by its form alone.
    static var answerFields: [String] { get }
    /// The member of its answer that lists the world's entries, which `page` cuts; `nil` where it has none, and for
    /// `truth`, whose items the asker gives.
    static var list: String? { get }
    
    /// Whether its answer reads the histories the records allow: the asker finds them only for a question that reads
    /// them, and work stopped in finding them bears only on its answer.
    var readsHistories: Bool { get }
    /// Whether this one, as its input asks it, answers once in a world with branches: where its type does, unless its
    /// input reads the histories of a branch.
    var isAnsweredOnceAsAsked: Bool { get }
    
    /// Reads the fields its row gives from `input`, reporting each value at fault there; `nil` where one is.
    init?(_ input: QuestionInput)
    
    /// Its answer in each of `branches`, in their order: the members its row gives. A branch is `nil` in a world
    /// without branches, and for a question answered once where no branch is given.
    func answers(in branches: [String?]) throws(QuestionRefusal) -> [[JSONMember]]
}

extension Question {
    static var list: String? {
        nil
    }
    
    var readsHistories: Bool {
        true
    }
    
    var isAnsweredOnceAsAsked: Bool {
        Self.isAnsweredOnce
    }
}
