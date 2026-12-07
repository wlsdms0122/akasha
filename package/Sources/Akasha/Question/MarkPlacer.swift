//
//  MarkPlacer.swift
//  Akasha
//

/// Adds marks to the histories of a world while a question is answered, never to its records. A mark is the start of an
/// event of its own that holds its time and its `occurrence_of`, and in the branches its recurrence holds in, so the
/// time phase places it as it places any event: where it may lie at more than one place, the histories hold every
/// placement. The world it gives keeps the canon of the world it adds to, so a mark is a point of the histories and
/// never an entry of the world.
struct MarkPlacer {
    // MARK: - Property
    private let world: WorldHistory
    /// The marks already placed in the histories of `world`.
    private let placed: [Mark]
    
    // MARK: - Initializer
    init(world: WorldHistory, placed: [Mark] = []) {
        self.world = world
        self.placed = placed
    }
    
    // MARK: - Public
    /// An id of the id grammar for the event of each name, in their order, naming no record of the world and no mark
    /// already placed in it.
    func ids(for names: [String]) -> [String: String] {
        var ids: [String: String] = [:]
        var taken = Set(placed.map(\.id))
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
    
    /// The marks `field` gives, `{<name>: <mark>}`, each read by `reader`, which holds the marks `ids` gives, with the
    /// id `ids` gives its name; those read whole, in their order.
    func marks(_ field: Field?, ids: [String: String], reader: FormReader) -> [Mark] {
        guard let field, let object = reader.jsonObject(field) else { return [] }
        
        var marks: [Mark] = []
        for member in object.members {
            let mark = Field(value: member.value, pointer: field.pointer.appending(member.name))
            guard RecordID(member.name) != nil, let id = ids[member.name] else {
                reader.report(.form, at: mark.pointer)
                continue
            }
            guard let read = Self.mark(mark, name: member.name, id: id, reader: reader) else { continue }
            
            marks.append(read)
        }
        
        return marks
    }
    
    /// The world with the event of each mark beside those already placed; `nil` where its records then leave no
    /// history.
    func history(with marks: [Mark]) -> WorldHistory? {
        let all = placed + marks
        let ids = Dictionary(all.map { ($0.name, $0.id) }) { first, _ in first }
        var records = world.canon.records
        for mark in all {
            guard let record = record(of: mark, ids: ids) else { return nil }
            
            records.append(record)
        }
        records.sort { $0.id.utf8.lexicographicallyPrecedes($1.id.utf8) }
        guard let marked = try? CanonValidator().time(Canon(records: records, branches: world.canon.branches)) else {
            return nil
        }
        
        return WorldHistory(canon: world.canon, history: marked.history, supervaluation: marked.supervaluation)
    }
    
    // MARK: - Private
    /// The record of the mark's event, whose time may name the marks `ids` gives by name; `nil` where it is not of an
    /// event's form.
    private func record(of mark: Mark, ids: [String: String]) -> CanonRecord? {
        let reader = FormReader(marks: ids)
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
        
        return CanonRecord(
            id: mark.id,
            form: form,
            references: reader.references,
            calendarValues: reader.calendarValues,
            object: object
        )
    }
    
    /// A mark, `{"time": <time>, "occurrence_of"?: <recurrence id>}`; `nil` where it is not of its form.
    private static func mark(_ field: Field, name: String, id: String, reader: FormReader) -> Mark? {
        guard var object = reader.object(field) else { return nil }
        
        let time = object.required("time", in: reader)
        // A recurrence of any branches: the mark's event holds in those its recurrence holds in.
        let recurrence = reader.id(object.field("occurrence_of"), of: .recurrence(branches: []))
        object.close(in: reader)
        let start = reader.problemCount
        guard let time, Time(time, reader: reader) != nil, reader.problemCount == start else { return nil }
        
        return Mark(name: name, id: id, time: time.value, occurrenceOf: recurrence)
    }
}
