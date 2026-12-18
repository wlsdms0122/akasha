//
//  StageGraph.swift
//  Akasha
//

/// The lines of each reading of one entity's stages where they may split or merge. Each choice of a stage for every
/// stop a start is `from` is read on its own, leaving out one that gives a reading two stops or makes one continue
/// itself, as no history makes it; a line holds where the stops' picks are one of the choices that give it. None past
/// `stage_choices` choices, where no choice is left, or where the branch a stop is read in is not known.
struct StageGraph {
    // MARK: - Property
    /// By branch and then stage, the lines of the stage's reading there. Absent where they are not known.
    let lines: [String?: [StageKey: [StageLine]]]
    
    // MARK: - Initializer
    /// `stages` are the entity's stages, `froms` by later stage the events of the stops its start is `from`,
    /// `candidates` by the event of each stop of the entity the stages it may belong to, `picks` by the event of each
    /// stop with more than one the pick among them, and `holders` by event the branches it holds in.
    init(
        stages: [StageKey],
        branches: [String?],
        froms: [StageKey: [String]],
        candidates: [String: [StageKey]],
        picks: [String: StagePick],
        holders: [String: [String?]]
    ) {
        var readings: [(branch: String?, key: StageKey)] = []
        for branch in branches {
            for key in stages where key.start.map({ holders[$0]?.contains(branch) == true }) ?? true {
                readings.append((branch: branch, key: key))
            }
        }
        // By reading, the stops its start is `from`, each with the branch it is read in.
        var continued: [[(stop: String, branch: String?)]] = []
        for reading in readings {
            var stops: [(stop: String, branch: String?)] = []
            for stop in froms[reading.key] ?? [] {
                let held = holders[stop] ?? []
                if held.contains(reading.branch) {
                    stops.append((stop: stop, branch: reading.branch))
                } else if held.count == 1 {
                    stops.append((stop: stop, branch: held[0]))
                } else {
                    self.lines = [:]
                    return
                }
            }
            continued.append(stops)
        }
        
        let named = Set(froms.values.flatMap { $0 })
        let open = candidates.filter { named.contains($0.key) && $0.value.count > 1 }.sorted { $0.key < $1.key }
        let limits = ResourceLimits.current
        var count = 1
        for (_, stages) in open {
            count *= stages.count
            guard limits.allows(count, within: .stageChoices) else {
                self.lines = [:]
                return
            }
        }
        
        // By branch and stage, each line of the reading with the choices of the open stops that give it.
        var found: [String?: [StageKey: [(line: [String?: Set<StageKey>], ways: [TimeFormula])]]] = [:]
        for choice in 0..<count {
            var chosen = candidates.compactMapValues { $0.count == 1 ? $0[0] : nil }
            var way: [TimeFormula] = []
            var rest = choice
            for (stop, stages) in open {
                let stage = stages[rest % stages.count]
                chosen[stop] = stage
                way += (picks[stop]?.picking(stage) ?? []).map { .atom($0) }
                rest /= stages.count
            }
            guard
                !Self.holdsTwoStops(chosen, holders: holders),
                let lines = Self.lines(of: readings, continued: continued, chosen: chosen)
            else {
                continue
            }
            
            for reading in readings {
                guard let line = lines[reading.branch]?[reading.key] else { continue }
                
                var given = found[reading.branch]?[reading.key] ?? []
                if let index = given.firstIndex(where: { $0.line == line }) {
                    given[index].ways.append(.all(way))
                } else {
                    given.append((line: line, ways: [.all(way)]))
                }
                found[reading.branch, default: [:]][reading.key] = given
            }
        }
        
        self.lines = found.mapValues { readings in
            readings.mapValues { given in
                given.map { StageLine(condition: given.count == 1 ? .always : .any($0.ways), stages: $0.line) }
            }
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Whether two stops that hold in a shared branch belong to one stage.
    private static func holdsTwoStops(_ chosen: [String: StageKey], holders: [String: [String?]]) -> Bool {
        let stops = chosen.sorted { $0.key < $1.key }
        for (index, stop) in stops.enumerated() {
            let held = holders[stop.key] ?? []
            for other in stops[(index + 1)...] where other.value == stop.value {
                if holders[other.key]?.contains(where: { held.contains($0) }) == true {
                    return true
                }
            }
        }
        
        return false
    }
    
    /// The line of each reading where the stops belong to the stages `chosen` gives; `nil` where a reading continues
    /// itself or continues a stop no stage is chosen for.
    private static func lines(
        of readings: [(branch: String?, key: StageKey)],
        continued: [[(stop: String, branch: String?)]],
        chosen: [String: StageKey]
    ) -> [String?: [StageKey: [String?: Set<StageKey>]]]? {
        var numbers: [String?: [StageKey: Int]] = [:]
        for (index, reading) in readings.enumerated() {
            numbers[reading.branch, default: [:]][reading.key] = index
        }
        var predecessors: [[Int]] = []
        for stops in continued {
            var numbered: [Int] = []
            for stop in stops {
                guard let stage = chosen[stop.stop], let number = numbers[stop.branch]?[stage] else { return nil }
                
                numbered.append(number)
            }
            predecessors.append(numbered)
        }
        
        // Each reading's predecessors through any number of starts, read in an order in which every reading comes
        // after its predecessors; a reading never placed continues itself.
        var ancestors = Array(repeating: Set<Int>(), count: readings.count)
        var waiting = predecessors.map(\.count)
        var successors = Array(repeating: [Int](), count: readings.count)
        for (index, numbered) in predecessors.enumerated() {
            for number in numbered {
                successors[number].append(index)
            }
        }
        var ready = waiting.indices.filter { waiting[$0] == 0 }
        var placed = 0
        while let index = ready.popLast() {
            placed += 1
            for successor in successors[index] {
                ancestors[successor].formUnion(ancestors[index].union([index]))
                waiting[successor] -= 1
                if waiting[successor] == 0 {
                    ready.append(successor)
                }
            }
        }
        guard placed == readings.count else { return nil }
        
        var lines: [String?: [StageKey: [String?: Set<StageKey>]]] = [:]
        for (index, reading) in readings.enumerated() {
            var line: [String?: Set<StageKey>] = [reading.branch: [reading.key]]
            for number in ancestors[index] {
                line[readings[number].branch, default: []].insert(readings[number].key)
            }
            for (other, found) in ancestors.enumerated()
            where found.contains(index) && readings[other].branch == reading.branch {
                line[reading.branch, default: []].insert(readings[other].key)
            }
            lines[reading.branch, default: [:]][reading.key] = line
        }
        
        return lines
    }
}
