//
//  EntityReading.swift
//  Akasha
//

/// An entity read at an anchor's point or at a time, in the stage `stage` names or else in one a reference to it
/// without `stage` may mean there, as `age` and `where` take it. A time is read over every instant it allows, as a mark
/// placed by it.
struct EntityReading {
    // MARK: - Property
    let entity: String
    let stage: String?
    let moment: Moment
    /// The world with the view's marks placed.
    let world: WorldHistory
    
    /// The marks of the view, already placed in the histories of `world`.
    private let marks: [Mark]
    /// The time as written, where `at` is one.
    private let time: JSONValue?
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let entity = input.reader.id(input.required("entity"), of: .entity)
        let stage = input.reader.stage(input.field("stage"), of: entity)
        let field = input.required("at")
        let moment = Moment(field, reader: input.reader)
        guard let entity, let moment, let field else { return nil }
        
        self.entity = entity
        self.stage = stage
        self.moment = moment
        self.world = input.world
        self.marks = input.view.marks
        if case .time = moment {
            self.time = field.value
        } else {
            self.time = nil
        }
    }
    
    // MARK: - Public
    /// The world whose histories place the point read at, those of `world` in which a time allows some instant, with
    /// the point and the anchor that names it; `nil` where a time allows none in any history.
    func placed() -> (world: WorldHistory, point: TimePoint, moment: Moment)? {
        if case let .anchor(anchor) = moment {
            let point = TimePoint.event(anchor.event, anchor.point == .start ? .start : .end)
            
            return (world: world, point: point, moment: moment)
        }
        guard let time else { return nil }
        
        let placer = MarkPlacer(world: world, placed: marks)
        let id = placer.ids(for: [""])[""] ?? ""
        guard let marked = placer.history(with: [Mark(name: "", id: id, time: time, occurrenceOf: nil)]) else {
            return nil
        }
        
        return (world: marked, point: .event(id, .start), moment: .anchor(Anchor(event: id, point: .start)))
    }
    
    /// The stages, read in the branch of `history`, that the reading may mean at `point`, the one `stage` names where
    /// it is in the branch, or else any of the entity's there, each with the histories in which it means it.
    func stages(in history: History, at point: TimePoint) -> [(key: StageKey, held: History)] {
        guard let node = history.node(of: point) else { return [] }
        
        return history.meanings(of: entity, stage: stage, at: node)
    }
    
    // MARK: - Private
}
