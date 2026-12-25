//
//  StageGraph.swift
//  Akasha
//

/// The lines of each reading of one entity's stages where they may split or merge. Each choice of a stage for every
/// stop a start is `from` is read on its own, leaving out one that gives a reading two stops or makes one continue
/// itself, as no history makes it. None past `stage_choices` choices, where no choice is left, or where the branch a
/// stop is read in is not known.
struct StageGraph {
    // MARK: - Property
    /// A line of a reading (`StageLine`) with the choices that give it: by stop with more than one candidate, the stage
    /// it belongs to.
    typealias Line = (
        stages: [String?: Set<StageKey>],
        past: [String?: Set<StageKey>],
        choices: [[StageStop: StageKey]]
    )
    
    /// By branch and then stage, the lines of the stage's reading there. Absent where they are not known.
    let lines: [String?: [StageKey: [Line]]]
    
    // MARK: - Initializer
    /// `stages` are the entity's stages, `froms` by later stage the stops its start is `from`, `candidates` by
    /// stop of the entity the stages it may belong to, and `holders` by event the branches it holds in.
    init(
        stages: [StageKey],
        branches: [String?],
        froms: [StageKey: [StageStop]],
        candidates: [StageStop: [StageKey]],
        holders: [String: [String?]]
    ) {
        var readings: [(branch: String?, key: StageKey)] = []
        for branch in branches {
            for key in stages where key.start.map({ holders[$0]?.contains(branch) == true }) ?? true {
                readings.append((branch: branch, key: key))
            }
        }
        // By reading, the stops its start is `from`, each with the branch it is read in.
        var continued: [[(stop: StageStop, branch: String?)]] = []
        for reading in readings {
            var stops: [(stop: StageStop, branch: String?)] = []
            for stop in froms[reading.key] ?? [] {
                let held = holders[stop.event] ?? []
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
        
        var found: [String?: [StageKey: [Line]]] = [:]
        for choice in 0..<count {
            var chosen = candidates.compactMapValues { $0.count == 1 ? $0[0] : nil }
            var way: [StageStop: StageKey] = [:]
            var rest = choice
            for (stop, stages) in open {
                way[stop] = stages[rest % stages.count]
                rest /= stages.count
            }
            chosen.merge(way) { _, open in open }
            guard
                !Self.holdsTwoStops(chosen, holders: holders),
                let lines = Self.lines(of: readings, continued: continued, chosen: chosen)
            else {
                continue
            }
            
            for reading in readings {
                guard let line = lines[reading.branch]?[reading.key] else { continue }
                
                var given = found[reading.branch]?[reading.key] ?? []
                if let index = given.firstIndex(where: { $0.stages == line.stages && $0.past == line.past }) {
                    given[index].choices.append(way)
                } else {
                    given.append((stages: line.stages, past: line.past, choices: [way]))
                }
                found[reading.branch, default: [:]][reading.key] = given
            }
        }
        self.lines = found
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Whether two stops that hold in a shared branch belong to one stage.
    private static func holdsTwoStops(_ chosen: [StageStop: StageKey], holders: [String: [String?]]) -> Bool {
        let stops = chosen.sorted { $0.key < $1.key }
        for (index, stop) in stops.enumerated() {
            let held = holders[stop.key.event] ?? []
            for other in stops[(index + 1)...] where other.value == stop.value {
                if holders[other.key.event]?.contains(where: { held.contains($0) }) == true {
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
        continued: [[(stop: StageStop, branch: String?)]],
        chosen: [StageStop: StageKey]
    ) -> [String?: [StageKey: (stages: [String?: Set<StageKey>], past: [String?: Set<StageKey>])]]? {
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
        
        var lines: [String?: [StageKey: (stages: [String?: Set<StageKey>], past: [String?: Set<StageKey>])]] = [:]
        for (index, reading) in readings.enumerated() {
            var past: [String?: Set<StageKey>] = [reading.branch: [reading.key]]
            for number in ancestors[index] {
                past[readings[number].branch, default: []].insert(readings[number].key)
            }
            var line = past
            for (other, found) in ancestors.enumerated()
            where found.contains(index) && readings[other].branch == reading.branch {
                line[reading.branch, default: []].insert(readings[other].key)
            }
            lines[reading.branch, default: [:]][reading.key] = (stages: line, past: past)
        }
        
        return lines
    }
}
