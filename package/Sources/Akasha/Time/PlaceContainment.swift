//
//  PlaceContainment.swift
//  Akasha
//

/// The places of the world and what contains what: a place contains itself, the places `within` it, and so on down. The
/// places are numbered from 1 in depth-first order, children in ascending code point order of their ids, so the places
/// a place contains are one run of numbers. A **mover** is a place whose place may change: one with a stay of its own
/// in some branch, one `within` another with an `exists` effect, which is in it only while it exists, or one
/// `within` a place with an `exists` effect. A world with none keeps this one tree for all time.
struct PlaceContainment {
    // MARK: - Property
    /// The places whose place may change.
    let movers: Set<String>
    /// The movers whose position is free where no lasting stay holds: those a `location` effect moves, and those
    /// `within` a place that may not exist.
    let free: Set<String>
    /// The free movers with no stay of their own and one stage at most in each branch: each is in the place its
    /// `within` names while that one exists, and where its position puts it otherwise.
    let loose: Set<String>
    /// The movers that are so by an `exists` effect of their own alone: each is in the place its `within` names while
    /// it exists, and nowhere else.
    let mortal: Set<String>
    /// By mover, the places of its participant entries.
    private let visited: [String: Set<String>]
    /// By place, the place its `within` names.
    private let parents: [String: String]
    /// By place, the places that contain it other than itself, the nearest first.
    private let containers: [String: [String]]
    /// By place, its number and the last number of a place it contains.
    private let runs: [String: ClosedRange<Int>]
    /// By place, the runs of numbers `fixedRuns(of:)` gives.
    private let fixed: [String: [ClosedRange<Int>]]
    /// The places in the order of their numbers: the one numbered i is at i - 1.
    let places: [String]
    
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
        var loose = Set<String>()
        var settled = Set<String>()
        var mortal = Set<String>()
        for record in canon.records {
            guard let event = record.event else { continue }
            
            for case let .exists(entity, change) in event.effects ?? [] {
                loose.formUnion(children[entity] ?? [])
                if within[entity] != nil {
                    mortal.insert(entity)
                }
                if case .laterStart = change {
                    settled.insert(entity)
                }
            }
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
        
        settled.formUnion(movers)
        movers.formUnion(loose)
        mortal.subtract(movers)
        movers.formUnion(mortal)
        free.formUnion(loose)
        loose.subtract(settled)
        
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
        
        let numbered = runs.sorted { $0.value.lowerBound < $1.value.lowerBound }.map(\.key)
        var fixed: [String: [ClosedRange<Int>]] = [:]
        for (place, run) in runs {
            var found: [ClosedRange<Int>] = []
            for number in run where Self.reaches(numbered[number - 1], place, within: within, movers: movers) {
                if let last = found.last, last.upperBound == number - 1 {
                    found[found.count - 1] = last.lowerBound...number
                } else {
                    found.append(number...number)
                }
            }
            fixed[place] = found
        }
        
        self.movers = movers
        self.free = free
        self.loose = loose
        self.mortal = mortal
        self.visited = visited
        self.parents = within
        self.containers = containers
        self.runs = runs
        self.fixed = fixed
        self.places = numbered
    }
    
    // MARK: - Public
    func contains(_ place: String, _ other: String) -> Bool {
        place == other || (containers[other] ?? []).contains(place)
    }
    
    /// The places that contain `place` other than itself.
    func containers(of place: String) -> [String] {
        containers[place] ?? []
    }
    
    /// The places that contain `place` other than itself at every instant of every history, the nearest first: those
    /// its climb up `within` meets up to the first mover, that mover among them.
    func fixedContainers(of place: String) -> [String] {
        guard !movers.contains(place) else { return [] }
        
        let chain = containers(of: place)
        
        return chain.firstIndex(where: movers.contains).map { Array(chain[...$0]) } ?? chain
    }
    
    /// The places that contain `place` other than itself at every instant of every history at which it exists: of a
    /// mortal one, the place its `within` names too, which always exists.
    func containersWhileExisting(of place: String) -> [String] {
        guard mortal.contains(place), let parent = parents[place] else { return fixedContainers(of: place) }
        
        return [parent] + fixedContainers(of: parent)
    }
    
    /// The places that contain `place` other than itself at some instant of some history: those on its `within`
    /// chain, and past each mover on it the places of the mover's stays and what may contain them in turn. Past a
    /// free mover, whose position may lie anywhere, every other place.
    func possibleContainers(of place: String) -> [String] {
        guard !movers.isEmpty else { return containers(of: place) }
        guard var found = climbed(from: place) else { return places.filter { $0 != place } }
        
        found.remove(place)
        
        return found.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
    
    /// The place the `within` of `place` names; `nil` for one in no place.
    func parent(of place: String) -> String? {
        parents[place]
    }
    
    /// The numbers of the places `place` contains; `nil` for a place no record gives or one in a cycle.
    func run(of place: String) -> ClosedRange<Int>? {
        runs[place]
    }
    
    /// The runs of numbers of the places `place` contains at every instant of every history with no mover between, in
    /// ascending order: itself, and those whose climb up `within` reaches it before a mover other than it.
    func fixedRuns(of place: String) -> [ClosedRange<Int>] {
        fixed[place] ?? []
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
    
    /// Whether the links that `within` gives lead from `place` to `mover` with no other mover between that an event
    /// moves, so that `place` goes where `mover` goes.
    func goesAlong(_ place: String, with mover: String) -> Bool {
        guard case let .mover(found) = climb(from: place, to: nil) else { return false }
        guard found != mover else { return true }
        guard isWithinParent(found), let parent = parents[found] else { return false }
        
        return goesAlong(parent, with: mover)
    }
    
    /// Whether the mover is in the place its `within` names at each instant at which both exist, as no event moves it.
    func isWithinParent(_ mover: String) -> Bool {
        loose.contains(mover) || mortal.contains(mover)
    }
    
    /// The loose places on the `within` chain from `place`, itself first.
    func looseContainers(of place: String) -> [String] {
        ([place] + containers(of: place)).filter(loose.contains)
    }
    
    /// The runs of numbers of the places a position of the place `mover` may lie at in the tree of another mover, that
    /// `outer`, the first the climb up `within` from them meets.
    func outerRuns(for mover: String) -> [(outer: String, run: ClosedRange<Int>)] {
        var runs: [(outer: String, run: ClosedRange<Int>)] = []
        for (index, place) in places.enumerated() where place != mover {
            guard case let .mover(outer) = climb(from: place, to: nil), outer != mover else { continue }
            
            let number = index + 1
            if let last = runs.last, last.outer == outer, last.run.upperBound == number - 1 {
                runs[runs.count - 1].run = last.run.lowerBound...number
            } else {
                runs.append((outer: outer, run: number...number))
            }
        }
        
        return runs
    }
    
    /// Where a position in what `mover` contains with no other mover between may lead on to: past the mortal places the
    /// way up `within` meets first, the loose place it comes to, another mover, or none.
    func onward(from mover: String) -> PlaceOnward {
        if loose.contains(mover) {
            return .loose(mover)
        }
        guard mortal.contains(mover), let parent = parents[mover] else { return .mover }
        guard case let .mover(next) = climb(from: parent, to: nil) else { return .none }
        
        return onward(from: next)
    }
    
    /// The numbered places in runs that `place` contains alike at an instant (`PlacePiece`), in the order of their
    /// numbers; the places `excluded` contains with no mover between (`fixedRuns(of:)`) lie out of it.
    func pieces(of place: String, excluding excluded: String?) -> [PlacePiece] {
        let skipped = excluded.map(fixedRuns) ?? []
        var pieces: [PlacePiece] = []
        for (index, other) in places.enumerated() {
            let number = index + 1
            var piece = PlacePiece(run: number...number, mover: nil, isInside: false)
            if !skipped.contains(where: { $0.contains(number) }) {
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
    /// The places on the `within` chain of `place` and, past each mover on it, on the chains of the places of the
    /// mover's stays, and so on; `nil` where a free mover lies on one.
    private func climbed(from place: String) -> Set<String>? {
        var found: Set<String> = []
        var pending = [place]
        var climbed: Set<String> = []
        while let next = pending.popLast() {
            guard climbed.insert(next).inserted else { continue }
            
            let chain = [next] + containers(of: next)
            for mover in chain where movers.contains(mover) {
                guard !free.contains(mover) else { return nil }
                
                pending += visited[mover] ?? []
            }
            found.formUnion(chain)
        }
        
        return found
    }
    
    /// Whether the climb from `place` up `within` reaches `container` before a mover other than it.
    private static func reaches(
        _ place: String,
        _ container: String,
        within: [String: String],
        movers: Set<String>
    ) -> Bool {
        var current: String? = place
        var visited = Set<String>()
        while let at = current, visited.insert(at).inserted {
            if at == container {
                return true
            }
            if movers.contains(at) {
                return false
            }
            current = within[at]
        }
        
        return false
    }
    
    private static func isPlace(_ id: String, in canon: Canon) -> Bool {
        canon.record(id)?.entity?.isPlace ?? false
    }
}
