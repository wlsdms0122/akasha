//
//  RecordQuestion.swift
//  Akasha
//

/// `record`: a record as the world holds it, with its `branches` where it has them, and for an event the ranges of its
/// start and of its end.
struct RecordQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = true
    static let input = #"{"id": <id>}"#
    static let answer = #"{"record": <record>, "start"?: <range>, "end"?: <range>}"#
    static let answerFields = [
        "record: the record, as it was put",
        "start, end: for an event, the ranges of its start and of its end"
    ]
    
    private let world: WorldHistory
    private let id: String
    
    /// Only an event's answer holds ranges.
    var readsHistories: Bool {
        world.canon.record(id)?.event != nil
    }
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        guard let id = input.reader.id(input.required("id"), of: .record) else { return nil }
        
        self.world = input.world
        self.id = id
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        guard let record = world.canon.record(id) else { return branches.map { _ in [] } }
        
        var members = [JSONMember(name: "record", value: .object(record.object))]
        if record.event != nil {
            members.append(JSONMember(name: "start", value: world.history.timeRange(of: .event(id, .start)).json))
            members.append(JSONMember(name: "end", value: world.history.timeRange(of: .event(id, .end)).json))
        }
        
        return branches.map { _ in members }
    }
    
    // MARK: - Private
}
