//
//  Impact.swift
//  Akasha
//

/// What differs between the world before a batch and the world after. Each part is its own property, so a part read
/// from histories joins without touching the others. Where the world before does not pass the stages, every part but
/// `records` is empty.
struct Impact: Equatable, Sendable {
    // MARK: - Property
    /// Each part as help gives it, in the order they are written: its name, what it lists, and the form of its
    /// entries with what each of their fields holds, from the entry's type.
    static var parts: [(name: String, lists: String, form: String, fields: [String])] {
        [
            ("records", "every record added, replaced or deleted", RecordChange.form, RecordChange.fields),
            (
                "moved",
                "every event before and after either of whose points has a different range",
                MovedEvent.form,
                MovedEvent.fields
            ),
            (
                "order",
                #"every pair of events, one of them moved or added, whose order differs, or, for an added one, is "#
                    + #"not "open""#,
                OrderChange.form,
                OrderChange.fields
            ),
            (
                "age",
                "every participant entry whose ages at the start of its presence differ",
                AgeChange.form,
                AgeChange.fields
            ),
            (
                "fluent",
                "for each event before and after, each fluent, knowing or believing of a participant whose truth at "
                    + "the event's start differs",
                FluentEntry.form,
                FluentEntry.fields
            ),
            (
                "truth",
                "every claim and statement whose truth differs, that is new or that is gone",
                TruthChange.form,
                TruthChange.fields
            ),
            ("open", "every open question that appears or goes away", OpenChange.form, OpenChange.fields)
        ]
    }
    
    /// In ascending code point order of their ids.
    let records: [RecordChange]
    /// In ascending code point order of their ids.
    let moved: [MovedEvent]
    /// By `a`, then `b`.
    let order: [OrderChange]
    /// By `event`, `entity`, `stage`, `branch` and its text in the compact form, each entry once.
    let age: [AgeChange]
    /// By `event`, `holds` in the compact form, and `branch`.
    let fluent: [FluentEntry]
    /// By the claim's name or the statement's id, then `branch`.
    let truth: [TruthChange]
    /// In the order open questions are listed in, then by `branch`.
    let open: [OpenChange]
    
    /// The parts in the order they are declared.
    var json: JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "records", value: .array(records.map(\.json))),
            JSONMember(name: "moved", value: .array(moved.map(\.json))),
            JSONMember(name: "order", value: .array(order.map(\.json))),
            JSONMember(name: "age", value: .array(age.map(\.json))),
            JSONMember(name: "fluent", value: .array(fluent.map(\.json))),
            JSONMember(name: "truth", value: .array(truth.map(\.json))),
            JSONMember(name: "open", value: .array(open.map(\.json)))
        ]))
    }
    
    // MARK: - Initializer
    init(
        records: [RecordChange],
        moved: [MovedEvent] = [],
        order: [OrderChange] = [],
        age: [AgeChange] = [],
        fluent: [FluentEntry] = [],
        truth: [TruthChange] = [],
        open: [OpenChange] = []
    ) {
        self.records = records
        self.moved = moved
        self.order = order
        self.age = age
        self.fluent = fluent
        self.truth = truth
        self.open = open
    }
    
    // MARK: - Lifecycle
    static func == (lhs: Impact, rhs: Impact) -> Bool {
        lhs.json == rhs.json
    }
    
    // MARK: - Public
    // MARK: - Private
}
