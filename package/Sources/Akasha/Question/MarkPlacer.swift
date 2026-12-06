//
//  MarkPlacer.swift
//  Akasha
//

/// Adds marks to the histories of a world while a question is answered, never to the world (AKASHA-6, Marks). A mark
/// is the start of an event of its own that holds its time and its `occurrence_of`, and in the branches its recurrence
/// holds in, so the time stage places it as it places any event: where it may lie at more than one place, the
/// histories hold every placement.
struct MarkPlacer {
    // MARK: - Property
    private let world: WorldHistory
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        self.world = world
    }
    
    // MARK: - Public
    /// An id of the id grammar for the event of each name, in their order, naming no record of the world.
    func ids(for names: [String]) -> [String: String] {
        var ids: [String: String] = [:]
        var taken: Set<String> = []
        for (index, name) in names.enumerated() {
            var id = "mark-\(index)"
            while world.canon.record(id) != nil || taken.contains(id) {
                id += "-"
            }
            taken.insert(id)
            ids[name] = id
        }
        
        return ids
    }
    
    /// `value` with each object `{"mark": <name>}` in it written as the anchor of the start of that mark's event,
    /// `ids` by name; one naming no mark is reported not of its form in `input`.
    func rewritten(
        _ value: JSONValue,
        at pointer: JSONPointer,
        ids: [String: String],
        input: QuestionInput
    ) -> JSONValue {
        switch value {
        case let .array(elements):
            return .array(elements.enumerated().map { index, element in
                rewritten(element, at: pointer.appending(index), ids: ids, input: input)
            })
            
        case let .object(object):
            if object.members.count == 1, let mark = object["mark"] {
                guard case let .string(name) = mark, let id = ids[name] else {
                    input.report(.form, at: pointer)
                    return value
                }
                
                return .object(JSONObject(distinct: [
                    JSONMember(name: "event", value: .string(id)),
                    JSONMember(name: "point", value: .string("start"))
                ]))
            }
            
            return .object(JSONObject(distinct: object.members.map { member in
                let value = rewritten(member.value, at: pointer.appending(member.name), ids: ids, input: input)
                
                return JSONMember(name: member.name, value: value)
            }))
            
        default:
            return value
        }
    }
    
    /// The world with the event of each mark; `nil` where its records then leave no history.
    func history(with marks: [Mark]) -> WorldHistory? {
        var records = world.canon.records
        for mark in marks {
            let reader = FormReader()
            var members = [
                JSONMember(name: "type", value: .string("event")),
                JSONMember(name: "id", value: .string(mark.id)),
                JSONMember(name: "summary", value: .string("")),
                JSONMember(name: "time", value: mark.time)
            ]
            if let recurrence = mark.occurrenceOf {
                members.append(JSONMember(name: "occurrence_of", value: .string(recurrence)))
                if let branches = world.canon.record(recurrence)?.recurrence?.branches {
                    members.append(JSONMember(name: "branches", value: .array(branches.map { .string($0) })))
                }
            }
            let object = JSONObject(distinct: members)
            guard
                let record = Record(object),
                let form = RecordForm(record, reader: reader),
                reader.problems.isEmpty
            else {
                return nil
            }
            
            
            records.append(CanonRecord(
                id: mark.id,
                form: form,
                references: reader.references,
                calendarValues: reader.calendarValues,
                object: object
            ))
        }
        records.sort { $0.id.utf8.lexicographicallyPrecedes($1.id.utf8) }
        
        let canon = Canon(records: records, branches: world.canon.branches)
        
        return try? CanonValidator(visitLimit: world.visitLimit).time(canon)
    }
    
    // MARK: - Private
}
