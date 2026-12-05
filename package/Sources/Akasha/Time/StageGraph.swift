//
//  StageGraph.swift
//  Akasha
//

/// The line of each reading of one entity's stages where they may split or merge (AKASHA-8, Stages and personal time;
/// AKASHA-9, Stages across branches): the readings it continues through any number of starts, through every branch
/// they pass, itself, and the readings of its own branch that continue it through any number of starts.
///
/// Which stage a stop belongs to is each history's, so each choice of a stage for every stop a start is `from` is read
/// on its own. A choice that gives a reading two stops or makes a reading continue itself is left out, as no history
/// makes it. A line is known where every choice left gives the same one; none is past `limit` choices, where no
/// choice is left, or where the branch a stop is read in is not known.
struct StageGraph {
    // MARK: - Property
    /// By branch and then stage, the line of the stage's reading there: by branch, the stages whose readings there are
    /// on it. Absent where it is not known.
    let lines: [String?: [StageKey: [String?: Set<StageKey>]]]
    
    // MARK: - Initializer
    /// `stages` are the entity's stages, `froms` by later stage the events of the stops its start is `from`,
    /// `candidates` by the event of each stop of the entity the stages it may belong to, and `holders` by event the
    /// branches it holds in.
    init(
        stages: [StageKey],
        branches: [String?],
        froms: [StageKey: [String]],
        candidates: [String: [StageKey]],
        holders: [String: [String?]],
        limit: Int = 256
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
        var count = 1
        for (_, stages) in open {
            count *= stages.count
            guard count <= limit else {
                self.lines = [:]
                return
            }
        }
        
        var found: [String?: [StageKey: [String?: Set<StageKey>]]]?
        var differing: [String?: Set<StageKey>] = [:]
        for choice in 0..<count {
            var chosen = candidates.compactMapValues { $0.count == 1 ? $0[0] : nil }
            var rest = choice
            for (stop, stages) in open {
                chosen[stop] = stages[rest % stages.count]
                rest /= stages.count
            }
            guard
                !Self.holdsTwoStops(chosen, holders: holders),
                let lines = Self.lines(of: readings, continued: continued, chosen: chosen)
            else {
                continue
            }
            guard let first = found else {
                found = lines
                continue
            }
            
            for reading in readings where first[reading.branch]?[reading.key] != lines[reading.branch]?[reading.key] {
                differing[reading.branch, default: []].insert(reading.key)
            }
        }
        
        var lines = found ?? [:]
        for (branch, keys) in differing {
            for key in keys {
                lines[branch]?[key] = nil
            }
        }
        self.lines = lines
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
