//
//  BetweenQuestion.swift
//  Akasha
//

/// `between`: the length from the point `from` names to the point `to` names.
struct BetweenQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = true
    static let input = #"{"from": <anchor>, "to": <anchor>}"#
    static let answer = #"{"least": <bound> | null, "most": <bound> | null}"#
    static let answerFields = [
        "least, most: the bounds of the length from the point from names to the point to names"
    ]
    
    private let world: WorldHistory
    private let from: Anchor
    private let to: Anchor
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let from = Anchor(input.required("from"), bareIdPoint: .start, reader: input.reader)
        let to = Anchor(input.required("to"), bareIdPoint: .start, reader: input.reader)
        guard let from, let to else { return nil }
        
        self.world = input.world
        self.from = from
        self.to = to
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let length = world.history.distance(from: point(of: from), to: point(of: to))
        let members = (length ?? DistanceRange(least: nil, most: nil)).members
        
        return branches.map { _ in members }
    }
    
    // MARK: - Private
    private func point(of anchor: Anchor) -> TimePoint {
        .event(anchor.event, anchor.point == .start ? .start : .end)
    }
}
