//
//  OrderQuestion.swift
//  Akasha
//

/// `order`: `before` where `a` ends no later than `b` starts in every history, `after` where `b` ends no later than `a`
/// starts in every history, and `open` otherwise.
struct OrderQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = true
    static let input = #"{"a": <event id>, "b": <event id>}"#
    static let answer = #"{"order": "before" | "after" | "open"}"#
    static let answerFields = [
        #"order: "before" where a ends no later than b starts in every history, "after" where b ends no later than "#
            + #"a starts in every history, "open" otherwise"#
    ]
    
    private let world: WorldHistory
    private let first: String
    private let second: String
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let first = input.reader.id(input.required("a"), of: .event)
        let second = input.reader.id(input.required("b"), of: .event)
        guard let first, let second else { return nil }
        
        self.world = input.world
        self.first = first
        self.second = second
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let order: EventOrder
        if world.history.precedes(first, second) {
            order = .before
        } else if world.history.precedes(second, first) {
            order = .after
        } else {
            order = .open
        }
        
        return branches.map { _ in [JSONMember(name: "order", value: .string(order.rawValue))] }
    }
    
    // MARK: - Private
}
