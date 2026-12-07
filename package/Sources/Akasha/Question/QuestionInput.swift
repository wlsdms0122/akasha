//
//  QuestionInput.swift
//  Akasha
//

/// A question's input as it is read: its object, the view it gives, and a reader gathering every value not of its
/// form, with every date, span and time held to its calendar, and every id it names, each looked up in the world it is
/// asked of. The reader holds the view's marks, so an anchor of the input may name one. A reader is shared by the
/// question and the asker as they read its fields, so it is a reference.
final class QuestionInput {
    // MARK: - Property
    let view: QuestionView
    let reader: FormReader
    
    /// The world as the view gives it, with the marks of the view placed in its histories and not in its canon.
    var world: WorldHistory {
        view.world
    }
    
    private var object: FieldObject
    private var found: [QuestionReason] = []
    
    // MARK: - Initializer
    /// `object` is the input with the members of its view already read into `view`.
    init(object: FieldObject, view: QuestionView) {
        self.object = object
        self.view = view
        self.reader = FormReader(marks: view.ids)
        self.found = view.reasons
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
        found += Self.reasons(of: other.problems) + Self.calendarReasons(of: other, in: world)
    }
    
    /// Every value at fault: each member the question's form does not give, each value its reader found not of its
    /// form, and each id of its reader that names no record of the world or a record of another type.
    func closedReasons() -> [QuestionReason] {
        object.close(in: reader)
        
        return found + Self.reasons(of: reader, in: world)
    }
    
    /// Every value at fault `reader` found reading a question's input asked of `world`: each value not of its form,
    /// and each id that names no record of the world or a record of another type.
    static func reasons(of reader: FormReader, in world: WorldHistory) -> [QuestionReason] {
        let references = reader.references.compactMap { reference -> QuestionReason? in
            guard let reason = reference.reason(of: "", in: world.canon) else { return nil }
            
            return QuestionReason(field: reason.field, problem: reason.problem == .absent ? .absent : .mismatch)
        }
        
        return reasons(of: reader.problems) + calendarReasons(of: reader, in: world) + references
    }
    
    // MARK: - Private
    private static func reasons(of problems: [FieldProblem]) -> [QuestionReason] {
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
    private static func calendarReasons(of other: FormReader, in world: WorldHistory) -> [QuestionReason] {
        let calendarReader = FormReader()
        CalendarConformance(canon: world.canon).hold(other.calendarValues, reader: calendarReader)
        
        return reasons(of: calendarReader.problems)
    }
}
