//
//  FormReader.swift
//  Akasha
//

/// Reads one record's values into their forms, gathering every value not of its form and every id the record refers
/// to. A reader is shared by the values of one record as they read each other, so it is a reference.
final class FormReader {
    // MARK: - Property
    private(set) var problems: [FieldProblem] = []
    private(set) var references: [Reference] = []
    private(set) var calendarValues: [CalendarValue] = []
    /// The id of each mark's event by the mark's name, for the marks of a question's view; a record's reader has none.
    let marks: [String: String]
    
    var problemCount: Int {
        problems.count
    }
    
    // MARK: - Initializer
    init(marks: [String: String] = [:]) {
        self.marks = marks
    }
    
    // MARK: - Public
    func report(_ problem: ShapeProblem, at pointer: JSONPointer) {
        problems.append(FieldProblem(pointer: pointer, problem: problem))
    }
    
    /// A value its calendar holds once every record is read.
    func add(_ value: CalendarValue) {
        calendarValues.append(value)
    }
    
    func object(_ field: Field?) -> FieldObject? {
        guard let field else { return nil }
        guard case let .object(object) = field.value else {
            report(.form, at: field.pointer)
            return nil
        }
        
        return FieldObject(object: object, pointer: field.pointer)
    }
    
    /// An object of any members, read as it is.
    func jsonObject(_ field: Field?) -> JSONObject? {
        guard let field else { return nil }
        guard case let .object(object) = field.value else {
            report(.form, at: field.pointer)
            return nil
        }
        
        return object
    }
    
    func array(_ field: Field?) -> [Field]? {
        guard let field else { return nil }
        guard case let .array(values) = field.value else {
            report(.form, at: field.pointer)
            return nil
        }
        
        return values.enumerated().map { Field(value: $1, pointer: field.pointer.appending($0)) }
    }
    
    func string(_ field: Field?) -> String? {
        guard let field else { return nil }
        guard case let .string(text) = field.value else {
            report(.form, at: field.pointer)
            return nil
        }
        
        return text
    }
    
    /// A string that is compared with others an author writes.
    func codePoints(_ field: Field?) -> CodePointString? {
        string(field).map { CodePointString($0) }
    }
    
    func strings(_ field: Field?) -> [String]? {
        guard let elements = array(field) else { return nil }
        
        let texts = elements.compactMap { string($0) }
        guard texts.count == elements.count else { return nil }
        
        return texts
    }
    
    func boolean(_ field: Field?) -> Bool? {
        guard let field else { return nil }
        guard case let .bool(value) = field.value else {
            report(.form, at: field.pointer)
            return nil
        }
        
        return value
    }
    
    /// A JSON number that is an integer.
    func integer(_ field: Field?) -> Int? {
        guard let field else { return nil }
        guard case let .number(number) = field.value, let integer = number.integer else {
            report(.form, at: field.pointer)
            return nil
        }
        
        return integer
    }
    
    func positiveInteger(_ field: Field?) -> Int? {
        guard let field, let integer = integer(field) else { return nil }
        guard integer > 0 else {
            report(.form, at: field.pointer)
            return nil
        }
        
        return integer
    }
    
    /// Any JSON value but `null`, for a field whose absence already says what `null` would (a relation's `value`).
    func value(_ field: Field?) -> JSONValue? {
        guard let field else { return nil }
        guard field.value != .null else {
            report(.form, at: field.pointer)
            return nil
        }
        
        return field.value
    }
    
    /// Whether the field holds `value`, for a field that may hold that value and no other (`"public": true`,
    /// `"ends": true`, `"knows": false`); absent, it does not.
    func flag(_ field: Field?, holding value: Bool) -> Bool {
        guard let field else { return false }
        guard field.value == .bool(value) else {
            report(.form, at: field.pointer)
            return false
        }
        
        return true
    }
    
    /// An id, which the reference phase holds to `requirement`.
    func id(_ field: Field?, of requirement: ReferenceRequirement) -> String? {
        guard let field else { return nil }
        guard case let .string(text) = field.value, RecordID(text) != nil else {
            report(.form, at: field.pointer)
            return nil
        }
        
        references.append(Reference(pointer: field.pointer, target: text, requirement: requirement))
        
        return text
    }
    
    func ids(_ field: Field?, of requirement: ReferenceRequirement) -> [String]? {
        guard let elements = array(field) else { return nil }
        
        let ids = elements.compactMap { id($0, of: requirement) }
        guard ids.count == elements.count else { return nil }
        
        return ids
    }
    
    /// An event id naming the stage of `entity` its start begins; the entity unread, its form alone.
    func stage(_ field: Field?, of entity: String?) -> String? {
        guard let entity else { return id(field, of: .event) }
        
        return id(field, of: .start(of: entity))
    }
    
    /// At least one branch id, each once.
    func branches(_ field: Field?) -> [String]? {
        distinctIds(field, of: .branch)
    }
    
    /// An array of at least one id, each once, which the reference phase holds to `requirement`.
    func distinctIds(_ field: Field?, of requirement: ReferenceRequirement) -> [String]? {
        guard let field, let elements = array(field) else { return nil }
        guard !elements.isEmpty else {
            report(.form, at: field.pointer)
            return nil
        }
        
        let start = problemCount
        var ids: [String] = []
        for element in elements {
            guard let id = id(element, of: requirement) else { continue }
            guard !ids.contains(id) else {
                report(.form, at: element.pointer)
                continue
            }
            
            ids.append(id)
        }
        guard problemCount == start else { return nil }
        
        return ids
    }
    
    /// Reports `"form"` at each change that, with an earlier one of the same key and stage, would leave a fluent
    /// either starts not holding just after their point: two starts of unequal values, each stopping the other, or a
    /// start and a stop of one value. A value `nil`, a relation without `value` or the one fluent of a key of knowing
    /// or believing, is one value among them.
    func consistentChanges<Key: Equatable>(
        _ changes: [(key: Key, stage: String?, value: JSONValue?, isStart: Bool, pointer: JSONPointer)]
    ) {
        for (index, given) in changes.enumerated() {
            let conflicts = changes[..<index].contains { earlier in
                guard earlier.key == given.key, earlier.stage == given.stage else { return false }
                guard earlier.isStart || given.isStart else { return false }
                
                return earlier.isStart == given.isStart ? earlier.value != given.value : earlier.value == given.value
            }
            if conflicts {
                report(.form, at: given.pointer)
            }
        }
    }
    
    /// A date's or a span's JSON form where no calendar holds it: an object whose values are integers, but an id
    /// under `calendar` and, where `era` is allowed, a date's, a string under `era`. Holding it to its calendar's units
    /// is `CalendarConformance`'s.
    func calendarObject(_ field: Field?, era allowsEra: Bool) -> JSONObject? {
        guard let field else { return nil }
        guard case let .object(object) = field.value else {
            report(.form, at: field.pointer)
            return nil
        }
        
        let start = problemCount
        for member in object.members {
            let value = Field(value: member.value, pointer: field.pointer.appending(member.name))
            switch member.name {
            case "calendar":
                _ = id(value, of: .calendar)
                
            case "era" where allowsEra:
                _ = string(value)
                
            default:
                _ = integer(value)
            }
        }
        guard problemCount == start else { return nil }
        
        return object
    }
    
    // MARK: - Private
}
