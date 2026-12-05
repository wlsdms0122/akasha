//
//  PlaceContainment.swift
//  Akasha
//

/// The places of the world and what contains what (AKASHA-4, Event fields read here): a place contains itself, the
/// places `within` it, and so on down. The places are numbered from 1 in depth-first order from each place `within`
/// no place, children in ascending code point order of their ids, so the places a place contains are one run of
/// numbers.
struct PlaceContainment {
    // MARK: - Property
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
    
    /// The numbers of the places `place` contains; `nil` for a place no record gives or one in a cycle.
    func run(of place: String) -> ClosedRange<Int>? {
        runs[place]
    }
    
    // MARK: - Private
}
