//
//  Choice.swift
//  Akasha
//

/// One finite choice a history makes and the nodes that name it, as `ChoiceTable` reads them.
enum Choice {
    // MARK: - Property
    /// The value of each `text` proposition with the string and no `truth`.
    case text(CodePointString, truth: Int)
    /// Which fluent of the key holds before their first change, among `values`, the values its fluents may hold there
    /// (`FluentKey.values`) and those the records give it.
    case initial(FluentKey, values: [JSONValue?], node: Int)
    /// The stage's position at the anchor's point.
    case position(StageKey, at: TimePoint, node: Int)
    /// Whether, and at which instant, the entity came to know in the branch through no recorded way.
    case knowing(entity: String, knowledge: Knowledge, branch: String?, instant: UnrecordedInstant)
    /// Whether, and at which instant, the entity came to believe the proposition in the branch through no recorded way.
    case believing(entity: String, proposition: Proposition, branch: String?, instant: UnrecordedInstant)
    /// Whether the stage took part in the event, in `role` where one is given.
    case participation(StageKey, event: String, role: CodePointString?, truth: Int)
    /// An instant of the event at which the stage was there where it took part, and its position then.
    case presence(StageKey, event: String, instant: Int, position: Int)
    
    /// The nodes that name the choice.
    var nodes: [Int] {
        switch self {
        case let .text(_, node), let .initial(_, _, node), let .position(_, _, node), let .participation(_, _, _, node):
            return [node]
            
        case let .knowing(_, _, _, instant), let .believing(_, _, _, instant):
            return [instant.node, instant.truth, instant.stage]
            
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
            
        case let .initial(key, values, node):
            return .initial(key, values: values, node: number(node))
            
        case let .position(key, point, node):
            return .position(key, at: point, node: number(node))
            
        case let .knowing(entity, knowledge, branch, instant):
            let instant = instant.renumbered(number)
            
            return .knowing(entity: entity, knowledge: knowledge, branch: branch, instant: instant)
            
        case let .believing(entity, proposition, branch, instant):
            let instant = instant.renumbered(number)
            
            return .believing(entity: entity, proposition: proposition, branch: branch, instant: instant)
            
        case let .participation(key, event, role, truth):
            return .participation(key, event: event, role: role, truth: number(truth))
            
        case let .presence(key, event, instant, position):
            return .presence(key, event: event, instant: number(instant), position: number(position))
        }
    }
    
    // MARK: - Private
}
