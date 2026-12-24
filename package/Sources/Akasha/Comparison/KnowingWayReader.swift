//
//  KnowingWayReader.swift
//  Akasha
//

/// Gathers the ways and stops of knowing an event's record gives, in the order the record gives them: a `participant`
/// way of each entry of its `participants` without `"knows": false`, a `uses` way of each entry of its `uses`, and, for
/// each `learns` effect, a `learns` way of its entity, or a stop with `ends`, and a `tells` way of the entity its
/// `from` names. A `public` way rests on the stages that hold the event's end, which the record alone does not give.
struct KnowingWayReader {
    // MARK: - Property
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    func ways(of record: CanonRecord) -> [KnowingWay] {
        guard let event = record.event else { return [] }
        
        var ways: [KnowingWay] = []
        for (index, participant) in (event.participants ?? []).enumerated() where participant.knows {
            ways.append(KnowingWay(
                entity: participant.entity,
                stage: participant.stage,
                name: .participant,
                event: record.id,
                field: JSONPointer().appending("participants").appending(index),
                learning: .event(record.id)
            ))
        }
        for (index, use) in (event.uses ?? []).enumerated() {
            let learning: Learning
            switch use.knowledge {
            case let .event(known):
                learning = .event(known)
                
            case let .proposition(proposition):
                learning = .proposition(proposition)
            }
            ways.append(KnowingWay(
                entity: use.entity,
                stage: use.stage,
                name: .uses,
                event: record.id,
                field: JSONPointer().appending("uses").appending(index),
                learning: learning,
                written: element(index, of: "uses", in: record)?["that"]
            ))
        }
        for (index, effect) in (event.effects ?? []).enumerated() {
            guard case let .learns(entity, stage, learning, from, _, ends, _) = effect else { continue }
            
            let field = JSONPointer().appending("effects").appending(index)
            let written = element(index, of: "effects", in: record)?["that"]
            ways.append(KnowingWay(
                entity: entity,
                stage: stage,
                name: .learns,
                isStop: ends,
                event: record.id,
                field: field,
                learning: learning,
                written: written,
                effect: index
            ))
            if let from {
                ways.append(KnowingWay(
                    entity: from.entity,
                    stage: from.stage,
                    name: .tells,
                    event: record.id,
                    field: field.appending("from"),
                    learning: learning,
                    written: written
                ))
            }
        }
        
        return ways
    }
    
    // MARK: - Private
    /// The element at `index` of the record's array `name`, an object.
    private func element(_ index: Int, of name: String, in record: CanonRecord) -> JSONObject? {
        guard
            case let .array(elements) = record.object[name],
            elements.indices.contains(index),
            case let .object(object) = elements[index]
        else {
            return nil
        }
        
        return object
    }
}
