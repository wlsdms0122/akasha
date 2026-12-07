//
//  MovedEvent.swift
//  Akasha
//

/// An entry of an impact's `moved`: an event that exists before and after a batch, either of whose points has a
/// different range.
struct MovedEvent: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"id": <event id>, "put": <boolean>, "start": <point move>, "end": <point move>}"#
    static let fields = [
        "id: the event",
        "put: true where the batch put the event, false where it moved only because of what the batch put",
        "start, end: its start and its end, each a <point move> \(PointMove.form)"
    ] + PointMove.fields.map { "  \($0)" }
    
    let id: String
    /// Whether the batch put the event, rather than moving it only through what it put.
    let isPut: Bool
    let start: PointMove
    let end: PointMove
    
    var json: JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "id", value: .string(id)),
            JSONMember(name: "put", value: .bool(isPut)),
            JSONMember(name: "start", value: start.json),
            JSONMember(name: "end", value: end.json)
        ]))
    }
    
    // MARK: - Initializer
    init(id: String, isPut: Bool, start: PointMove, end: PointMove) {
        self.id = id
        self.isPut = isPut
        self.start = start
        self.end = end
    }
    
    // MARK: - Public
    // MARK: - Private
}
