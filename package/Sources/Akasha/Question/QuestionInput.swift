//
//  QuestionInput.swift
//  Akasha
//

/// A question's input as it is read (AKASHA-6, Answers): its object, a reader gathering every value not of its form,
/// with every date, span and time held to its calendar, and every id it names, each looked up in the world it is
/// asked of. A reader is shared by the question and the asker as they read its fields, so it is a reference.
final class QuestionInput {
    // MARK: - Property
    let world: WorldHistory
    let reader = FormReader()
    
    private var object: FieldObject
    private var found: [QuestionReason] = []
    /// The events of marks, which no record of the world is, so ids naming them are not looked up.
    private var marks: Set<String> = []
    
    // MARK: - Initializer
    init(object: JSONObject, world: WorldHistory) {
        self.object = FieldObject(object: object, pointer: JSONPointer())
        self.world = world
    }
    
    // MARK: - Public
    func field(_ name: String) -> Field? {
        object.field(name)
    }
    
    func required(_ name: String) -> Field? {
        object.required(name, in: reader)
    }
    
    func report(_ problem: QuestionProblem, at pointer: JSONPointer) {
        found.append(QuestionReason(field: pointer.text, problem: problem))
    }
    
    /// Takes the problems of a value read by a reader of its own, as a `truth` item is, whose ids are not looked up.
    func take(_ other: FormReader) {
        found += reasons(of: other.problems) + calendarReasons(of: other)
    }
    
    /// Makes ids naming the events of marks pass as events.
    func add(marks ids: [String]) {
        marks.formUnion(ids)
    }
    
    /// Every value at fault: each member the question's form does not give, each value its reader found not of its
    /// form, and each id of its reader that names no record of the world or a record of another type.
    func closedReasons() -> [QuestionReason] {
        object.close(in: reader)
        let references = reader.references.compactMap { reference -> QuestionReason? in
            guard !marks.contains(reference.target) else { return nil }
            guard let reason = reference.reason(of: "", in: world.canon) else { return nil }
            
            return QuestionReason(field: reason.field, problem: reason.problem == .absent ? .absent : .mismatch)
        }
        
        return found + reasons(of: reader.problems) + calendarReasons(of: reader) + references
    }
    
    // MARK: - Private
    private func reasons(of problems: [FieldProblem]) -> [QuestionReason] {
        problems.map { problem in
            let kind: QuestionProblem
            switch problem.problem {
            case .missing:
                kind = .missing
                
            case .extra:
                kind = .extra
                
            default:
                kind = .form
            }
            
            return QuestionReason(field: problem.pointer.text, problem: kind)
        }
    }
    
    /// A date, span or time not of its calendar is not of its form, and in a world without a reference calendar
    /// neither is any date, span, part list or `age` proposition.
    private func calendarReasons(of other: FormReader) -> [QuestionReason] {
        let calendarReader = FormReader()
        CalendarConformance(canon: world.canon).hold(other.calendarValues, reader: calendarReader)
        
        return reasons(of: calendarReader.problems)
    }
}
