//
//  Choice.swift
//  Akasha
//

/// One finite choice a history makes (AKASHA-2, Truth) and the nodes that name it, as `ChoiceTable` reads them.
enum Choice {
    // MARK: - Property
    /// The value of each `text` proposition with the string and no `truth`.
    case text(String, truth: Int)
    /// The value of the entity's key before its first change, among `values`, the values the records give it.
    case attribute(entity: String, key: String, values: [JSONValue], node: Int)
    /// Whether the relation holds before its first change.
    case relation(entity: String, relation: String, counterpart: String, truth: Int)
    /// The stage's position at the anchor's point.
    case position(StageKey, at: TimePoint, node: Int)
    /// Whether, and at which instant, the entity came to know through no recorded way.
    case knowing(entity: String, knowledge: Knowledge, instant: Int, truth: Int)
    /// Whether, and at which instant, the entity came to believe the proposition through no recorded way.
    case believing(entity: String, proposition: Proposition, instant: Int, truth: Int)
    /// Whether the stage took part in the event, in `role` where one is given.
    case participation(StageKey, event: String, role: String?, truth: Int)
    /// An instant of the event at which the stage was there where it took part, and its position then.
    case presence(StageKey, event: String, instant: Int, position: Int)
    
    /// The nodes that name the choice.
    var nodes: [Int] {
        switch self {
        case let .text(_, node), let .attribute(_, _, _, node), let .relation(_, _, _, node),
             let .position(_, _, node), let .participation(_, _, _, node):
            return [node]
            
        case let .knowing(_, _, instant, truth), let .believing(_, _, instant, truth):
            return [instant, truth]
            
        case let .presence(_, _, instant, position):
            return [instant, position]
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// The same choice with each node read as `number` gives it.
    func renumbered(_ number: (Int) -> Int) -> Choice {
        switch self {
        case let .text(text, truth):
            return .text(text, truth: number(truth))
            
        case let .attribute(entity, key, values, node):
            return .attribute(entity: entity, key: key, values: values, node: number(node))
            
        case let .relation(entity, relation, counterpart, truth):
            return .relation(entity: entity, relation: relation, counterpart: counterpart, truth: number(truth))
            
        case let .position(key, point, node):
            return .position(key, at: point, node: number(node))
            
        case let .knowing(entity, knowledge, instant, truth):
            return .knowing(entity: entity, knowledge: knowledge, instant: number(instant), truth: number(truth))
            
        case let .believing(entity, proposition, instant, truth):
            return .believing(entity: entity, proposition: proposition, instant: number(instant), truth: number(truth))
            
        case let .participation(key, event, role, truth):
            return .participation(key, event: event, role: role, truth: number(truth))
            
        case let .presence(key, event, instant, position):
            return .presence(key, event: event, instant: number(instant), position: number(position))
        }
    }
    
    // MARK: - Private
}
