//
//  AgeQuestion.swift
//  Akasha
//

/// `age`: the entity's ages at an anchor's point or a time, joined over the stages the reading may mean there, `null`
/// where none may.
///
/// Each stage's ages are taken over every history, not only those where the reading means that stage, so where the
/// stages leave the age open they may be wider than the exact ones.
struct AgeQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"entity": <id>, "stage"?: <event id>, "at": <anchor or time>}"#
    static let answer = #"{"ages": <ages> | null}"#
    static let answerFields = [
        "ages: the entity's ages at the point, in the stage given or else the one meant there, null where it has none"
    ]
    
    private let reading: EntityReading
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        guard let reading = EntityReading(input) else { return nil }
        
        self.reading = reading
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let placed = reading.placed()
        
        return branches.map { branch in
            var ages: AgeRange?
            if let placed {
                let history = placed.world.history.reading(in: branch)
                let ranges = reading.stages(in: history, at: placed.point).compactMap { key in
                    history.ages(of: key, at: placed.point)
                }
                ages = ranges.first.map { first in ranges.dropFirst().reduce(first) { $0.joined(with: $1) } }
            }
            
            return [JSONMember(name: "ages", value: AgeRange.json(of: ages))]
        }
    }
    
    // MARK: - Private
}
