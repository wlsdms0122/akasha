//
//  QuestionFixture.swift
//  AkashaTests
//

@testable import Akasha

/// Worlds for the questions' tests, held to the phases up to the time phase, and their answers and refusals written in
/// the compact form.
struct QuestionFixture {
    // MARK: - Property
    /// Mara is born at the start of year 1, feasts at the inn in the city at the start of month 2 of year 11, and dies
    /// at the start of year 30.
    static let world = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "mara", "kind": "person", "name": "Mara", "aliases": ["the weaver"]}"#,
        #"{"type": "entity", "id": "city", "kind": "place"}"#,
        #"{"type": "entity", "id": "inn", "kind": "place", "within": "city"}"#,
        TimeFixture.event("ev_birth", TimeFixture.year(1) + #", "effects": [{"kind": "exists", "entity": "mara"}]"#),
        TimeFixture.event("ev_feast", #"""
            "time": {"at": {"year": 11, "month": 2, "day": 1, "hour": 0}}, "place": "inn",
            "participants": [{"entity": "mara"}]
            """#),
        TimeFixture.event(
            "ev_death",
            TimeFixture.year(30) + #", "effects": [{"kind": "exists", "entity": "mara", "ends": true}]"#
        )
    ]
    
    private let time = TimeFixture()
    private let parser = JSONParser()
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    func world(_ texts: [String] = QuestionFixture.world) throws -> WorldHistory {
        try CanonValidator().time(try time.canon(texts))
    }
    
    func input(_ text: String, in world: WorldHistory) throws -> QuestionInput {
        QuestionInput(object: try time.object(text), world: world)
    }
    
    /// The answer in one branch, `nil` in a world without branches.
    func answer(of question: (any Question)?, in branch: String? = nil) throws -> String {
        guard let question else { throw JSONParseError.syntax(offset: 0) }
        
        let members = try question.answers(in: [branch]).first ?? []
        
        return writer.write(.object(JSONObject(distinct: members)))
    }
    
    /// What the asker answers or refuses.
    func asked(_ name: String, _ input: String, in world: WorldHistory) -> String {
        do {
            return writer.write(try QuestionAsker(world: world).answer(name, input: Array(input.utf8)))
        } catch {
            return writer.write(error.json)
        }
    }
    
    /// A refusal with these reasons, as `field` and `problem` pairs.
    func refusal(_ reasons: [(String, QuestionProblem)]) -> String {
        writer.write(QuestionRefusal(reasons: reasons.map { QuestionReason(field: $0.0, problem: $0.1) }).json)
    }
    
    func expected(_ text: String) throws -> String {
        writer.write(try parser.parse(Array(text.utf8)))
    }
    
    // MARK: - Private
}
