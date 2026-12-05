//
//  StayTable.swift
//  Akasha
//

/// The stays of the world's entities (AKASHA-4, Whereabouts in one history), read once from every event: one for each
/// participant entry with a place, the entry's own or else the event's, over the entry's presence, and one for each
/// `location` effect, at the event's end. `located` and the `travel` check read them.
struct StayTable {
    // MARK: - Property
    /// The entities with a stay, in ascending code point order.
    let entities: [String]
    /// By entity, in ascending code point order of their events' ids.
    private let stays: [String: [Stay]]
    
    /// Every stay of every entity.
    var all: [Stay] {
        entities.flatMap { stays[$0] ?? [] }
    }
    
    // MARK: - Initializer
    init(canon: Canon, table: PointTable) {
        var stays: [String: [Stay]] = [:]
        for record in canon.records {
            guard let event = record.event else { continue }
            
            let id = record.id
            let start = table.node(.event(id, .start))
            let end = table.node(.event(id, .end))
            for (index, participant) in (event.participants ?? []).enumerated() {
                guard let place = participant.place ?? event.place else { continue }
                
                stays[participant.entity, default: []].append(Stay(
                    entity: participant.entity,
                    stage: participant.stage,
                    event: id,
                    place: place,
                    from: participant.from == nil ? start : table.node(.entry(id, index: index, .start)),
                    to: participant.to == nil ? end : table.node(.entry(id, index: index, .end)),
                    means: nil,
                    isLocation: false,
                    isExplained: false
                ))
            }
            for effect in event.effects ?? [] {
                guard case let .location(entity, stage, place, way, means) = effect else { continue }
                
                stays[entity, default: []].append(Stay(
                    entity: entity,
                    stage: stage,
                    event: id,
                    place: place,
                    from: end,
                    to: end,
                    means: means,
                    isLocation: true,
                    isExplained: way != nil
                ))
            }
        }
        
        self.entities = stays.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        self.stays = stays
    }
    
    // MARK: - Public
    /// The stays of the entity whose event holds in the map's branch and whose entry or effect may mean the stage.
    func stays(of key: StageKey, in map: StageMap) -> [Stay] {
        (stays[key.entity] ?? []).filter { stay in
            map.branches(of: stay.event).contains(map.branch)
                && map.stages(meant: stay.entity, stage: stay.stage, at: stay.event).contains(key)
        }
    }
    
    // MARK: - Private
}
