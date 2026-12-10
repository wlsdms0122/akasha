//
//  PlaceContainment.swift
//  Akasha
//

/// The places of the world and what contains what: a place contains itself, the places `within` it, and so on down. The
/// places are numbered from 1 in depth-first order from each place `within` no place, children in ascending code point
/// order of their ids, so the places a place contains are one run of numbers. A **mover** is a place with a stay of its
/// own in some branch: a participant entry or a `location` effect for it. A world with none keeps this one tree for all
/// time.
struct PlaceContainment {
    // MARK: - Property
    /// The places with a stay of their own.
    let movers: Set<String>
    /// The movers a `location` effect moves, whose position is free between their lasting stays.
    let free: Set<String>
    /// By mover, the places of its participant entries.
    private let visited: [String: Set<String>]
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
        var free = Set<String>()
        var visited: [String: Set<String>] = [:]
        for record in canon.records {
            guard let event = record.event else { continue }
            
            for participant in event.participants ?? [] where Self.isPlace(participant.entity, in: canon) {
                movers.insert(participant.entity)
                if let place = participant.place ?? event.place {
                    visited[participant.entity, default: []].insert(place)
                }
            }
            for effect in event.effects ?? [] {
                if case let .location(entity, _, _, _, _) = effect, Self.isPlace(entity, in: canon) {
                    movers.insert(entity)
                    free.insert(entity)
                }
            }
        }
        
        var containers: [String: [String]] = [:]
        for place in within.keys {
            var chain: [String] = []
            var current = within[place]
            // A cycle refuses at the shape phase; the visited check only keeps this loop finite.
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
        self.free = free
        self.visited = visited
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
    
    /// The places that contain `place` other than itself at some instant of some history: those on its `within`
    /// chain, and past each mover on it the places of the mover's stays and what may contain them in turn. Past a
    /// mover a `location` effect moves, whose position may lie anywhere, every other place.
    func possibleContainers(of place: String) -> [String] {
        guard !movers.isEmpty else { return containers(of: place) }
        
        var found: Set<String> = []
        var pending = [place]
        var climbed: Set<String> = []
        while let next = pending.popLast() {
            guard climbed.insert(next).inserted else { continue }
            
            let chain = [next] + containers(of: next)
            for mover in chain where movers.contains(mover) {
                guard !free.contains(mover) else { return places.filter { $0 != place } }
                
                pending += (visited[mover] ?? []).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            }
            found.formUnion(chain)
        }
        found.remove(place)
        
        return found.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
    
    /// Whether a mover a `location` effect moves may contain `place` at some instant of some history, so that its
    /// position may decide what contains the place there: one on its `within` chain, or past a mover on it, on the
    /// chain of a place of one of that mover's stays, and so on.
    func mayMoveFreely(_ place: String) -> Bool {
        guard !free.isEmpty else { return false }
        
        var pending = [place]
        var climbed: Set<String> = []
        while let next = pending.popLast() {
            guard climbed.insert(next).inserted else { continue }
            
            for mover in [next] + containers(of: next) where movers.contains(mover) {
                guard !free.contains(mover) else { return true }
                
                pending += visited[mover] ?? []
            }
        }
        
        return false
    }
    
    /// The place the `within` of `place` names; `nil` for one in no place.
    func parent(of place: String) -> String? {
        parents[place]
    }
    
    /// The numbers of the places `place` contains; `nil` for a place no record gives or one in a cycle.
    func run(of place: String) -> ClosedRange<Int>? {
        runs[place]
    }
    
    /// Whether no mover lies on the place's `within` chain, itself included, so what contains it is the same at every
    /// instant of every history.
    func isStatic(_ place: String) -> Bool {
        guard !movers.isEmpty else { return true }
        guard case .missed = climb(from: place, to: nil) else { return false }
        
        return true
    }
    
    /// What the climb from `place` up its `within` chain meets first: `container`, the chain's end, or a mover other
    /// than `container`, `place` itself first; with no `container`, the end or a mover.
    func climb(from place: String, to container: String?) -> PlaceClimb {
        var current: String? = place
        var visited = Set<String>()
        while let at = current, visited.insert(at).inserted {
            if at == container {
                return .reached
            }
            if movers.contains(at) {
                return .mover(at)
            }
            current = parents[at]
        }
        
        return .missed
    }
    
    /// The numbered places in runs that `place` contains alike at an instant (`PlacePiece`), in the order of their
    /// numbers; the places `excluded` contains in its tree lie out of it.
    func pieces(of place: String, excluding excluded: String?) -> [PlacePiece] {
        let skipped = excluded.flatMap { runs[$0] }
        var pieces: [PlacePiece] = []
        for (index, other) in places.enumerated() {
            let number = index + 1
            var piece = PlacePiece(run: number...number, mover: nil, isInside: false)
            if !(skipped?.contains(number) ?? false) {
                switch climb(from: other, to: place) {
                case .reached:
                    piece = PlacePiece(run: number...number, mover: nil, isInside: true)
                    
                case .missed:
                    break
                    
                case let .mover(mover):
                    piece = PlacePiece(run: number...number, mover: mover, isInside: false)
                }
            }
            if let last = pieces.last, last.isAlike(piece) {
                pieces[pieces.count - 1] = last.extended(to: number)
            } else {
                pieces.append(piece)
            }
        }
        
        return pieces
    }
    
    // MARK: - Private
    private static func isPlace(_ id: String, in canon: Canon) -> Bool {
        canon.record(id)?.entity?.isPlace ?? false
    }
}
