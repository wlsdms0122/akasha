//
//  PlaceContainment.swift
//  Akasha
//

/// The places of the world and what contains what (AKASHA-4, Event fields read here): a place contains itself, the
/// places `within` it, and so on down. The places are numbered from 1 in depth-first order from each place `within`
/// no place, children in ascending code point order of their ids, so the places a place contains are one run of
/// numbers. A **mover** is a place with a stay of its own in some branch: a participant entry or a `location` effect
/// for it (AKASHA-4, Whereabouts in one history). A world with none keeps this one tree for all time.
struct PlaceContainment {
    // MARK: - Property
    /// The places with a stay of their own.
    let movers: Set<String>
    /// By place, the place its `within` names.
    private let parents: [String: String]
    /// By place, the places that contain it other than itself, the nearest first.
    private let containers: [String: [String]]
    /// By place, its number and the last number of a place it contains.
    private let runs: [String: ClosedRange<Int>]
    
    /// The places in the order of their numbers: the one numbered i is at i - 1.
    var places: [String] {
        runs.sorted { $0.value.lowerBound < $1.value.lowerBound }.map(\.key)
    }
    
    // MARK: - Initializer
    init(canon: Canon) {
        var within: [String: String] = [:]
        var children: [String: [String]] = [:]
        var roots: [String] = []
        for record in canon.records {
            guard let entity = record.entity, entity.isPlace else { continue }
            
            if let parent = entity.within {
                within[record.id] = parent
                children[parent, default: []].append(record.id)
            } else {
                roots.append(record.id)
            }
        }
        
        var movers = Set<String>()
        for record in canon.records {
            guard let event = record.event else { continue }
            
            for participant in event.participants ?? [] where Self.isPlace(participant.entity, in: canon) {
                movers.insert(participant.entity)
            }
            for effect in event.effects ?? [] {
                if case let .location(entity, _, _, _, _) = effect, Self.isPlace(entity, in: canon) {
                    movers.insert(entity)
                }
            }
        }
        
        var containers: [String: [String]] = [:]
        for place in within.keys {
            var chain: [String] = []
            var current = within[place]
            // A cycle refuses at the shape stage; the visited check only keeps this loop finite.
            while let parent = current, parent != place, !chain.contains(parent) {
                chain.append(parent)
                current = within[parent]
            }
            containers[place] = chain
        }
        
        var runs: [String: ClosedRange<Int>] = [:]
        var count = 0
        func number(_ place: String) {
            count += 1
            let first = count
            for child in (children[place] ?? []).sorted(by: { $0.utf8.lexicographicallyPrecedes($1.utf8) }) {
                number(child)
            }
            runs[place] = first...count
        }
        for root in roots.sorted(by: { $0.utf8.lexicographicallyPrecedes($1.utf8) }) {
            number(root)
        }
        
        self.movers = movers
        self.parents = within
        self.containers = containers
        self.runs = runs
    }
    
    // MARK: - Public
    func contains(_ place: String, _ other: String) -> Bool {
        place == other || (containers[other] ?? []).contains(place)
    }
    
    /// The places that contain `place` other than itself.
    func containers(of place: String) -> [String] {
        containers[place] ?? []
    }
    
    /// The place the `within` of `place` names; `nil` for one in no place.
    func parent(of place: String) -> String? {
        parents[place]
    }
    
    /// The numbers of the places `place` contains; `nil` for a place no record gives or one in a cycle.
    func run(of place: String) -> ClosedRange<Int>? {
        runs[place]
    }
    
    // MARK: - Private
    private static func isPlace(_ id: String, in canon: Canon) -> Bool {
        canon.record(id)?.entity?.isPlace ?? false
    }
}
