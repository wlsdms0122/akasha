//
//  Participant.swift
//  Akasha
//

/// A participant entry of an event (AKASHA-5, Events): one presence of a stage of its entity in the event.
struct Participant: Equatable {
    // MARK: - Property
    let entity: String
    let stage: String?
    let role: String?
    let place: String?
    /// Where the presence begins and ends, the event's start and end without them (AKASHA-8, Events in time).
    let from: Moment?
    let to: Moment?
    let lived: SpanRange?
    /// Whether taking part is a way of knowing the event, `false` only as `"knows": false` (AKASHA-4).
    let knows: Bool
    
    // MARK: - Initializer
    init?(_ field: Field, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let role = reader.string(object.field("role"))
        let place = reader.id(object.field("place"), of: .place)
        let from = Moment(object.field("from"), reader: reader)
        let to = Moment(object.field("to"), reader: reader)
        let lived = SpanRange(object.field("lived"), reader: reader)
        let knows = !reader.flag(object.field("knows"), holding: false)
        object.close(in: reader)
        guard reader.problemCount == start, let entity else { return nil }
        
        self.entity = entity
        self.stage = stage
        self.role = role
        self.place = place
        self.from = from
        self.to = to
        self.lived = lived
        self.knows = knows
    }
    
    // MARK: - Public
    // MARK: - Private
}
