//
//  StageCourse.swift
//  Akasha
//

/// The line of each reading of one entity's stages where they are one course: in each branch, the readings that reach
/// one root through the stops their starts are `from` are on one line, with the root's predecessors read in other
/// branches. A reading reaches a root in every history where it reaches that root alone over every stage each stop
/// may belong to, as each history continues one of them.
struct StageCourse {
    // MARK: - Property
    /// By branch and then stage, the line of the stage's reading there; `nil` where the stages are not one course: a
    /// stage starts `from` several stops or two stages sharing a branch start `from` one, a reading in some branch
    /// reaches no root or more than one, or a root continues a stop of several stages or of a stage on its line.
    let lines: [String?: [StageKey: [String?: Set<StageKey>]]]?
    
    // MARK: - Initializer
    /// `stages` are the entity's stages, `froms` by later stage the events of the stops its start is `from`,
    /// `candidates` by the event of each stop of the entity the stages it may belong to, and `holders` by event the
    /// branches it holds in.
    init(
        stages: [StageKey],
        branches: [String?],
        froms: [StageKey: [String]],
        candidates: [String: [StageKey]],
        holders: [String: [String?]]
    ) {
        // The first stop the reading's start is `from`, the branch it is read in and the stages it may belong to; none
        // where the branch is not known.
        func predecessor(of key: StageKey, in branch: String?) -> (branch: String?, stages: [StageKey])? {
            guard let stop = froms[key]?.first else { return nil }
            
            let held = holders[stop] ?? []
            if held.contains(branch) {
                return (branch: branch, stages: candidates[stop] ?? [])
            }
            
            return held.count == 1 ? (branch: held[0], stages: candidates[stop] ?? []) : (branch: branch, stages: [])
        }
        
        var continuing: [String: [[String?]]] = [:]
        for (key, stops) in froms {
            for stop in stops {
                continuing[stop, default: []].append(key.start.flatMap { holders[$0] } ?? [])
            }
        }
        let mayMerge = froms.values.contains { $0.count > 1 }
        let maySplit = continuing.values.contains { held in
            held.indices.contains { index in
                held[(index + 1)...].contains { other in other.contains { held[index].contains($0) } }
            }
        }
        guard
            !mayMerge,
            !maySplit
        else {
            self.lines = nil
            return
        }
        
        var lines: [String?: [StageKey: [String?: Set<StageKey>]]] = [:]
        for branch in branches {
            let readings = stages.filter { key in key.start.map { holders[$0]?.contains(branch) == true } ?? true }
            let roots = Set(readings.filter { predecessor(of: $0, in: branch).map { $0.branch != branch } ?? true })
            var reached: [StageKey: StageKey] = [:]
            for key in readings {
                var found: Set<StageKey> = []
                var visited: Set<StageKey> = [key]
                var pending = [key]
                while let stage = pending.popLast() {
                    if roots.contains(stage) {
                        found.insert(stage)
                        continue
                    }
                    for next in predecessor(of: stage, in: branch)?.stages ?? [] where visited.insert(next).inserted {
                        pending.append(next)
                    }
                }
                guard found.count == 1, let root = found.first else {
                    self.lines = nil
                    return
                }
                
                reached[key] = root
            }
            
            var courses: [StageKey: [String?: Set<StageKey>]] = [:]
            for root in roots {
                var line: [String?: Set<StageKey>] = [branch: Set(readings.filter { reached[$0] == root })]
                var current = (key: root, branch: branch)
                while let predecessor = predecessor(of: current.key, in: current.branch) {
                    guard
                        predecessor.stages.count == 1,
                        line[predecessor.branch]?.contains(predecessor.stages[0]) != true
                    else {
                        self.lines = nil
                        return
                    }
                    
                    current = (key: predecessor.stages[0], branch: predecessor.branch)
                    line[current.branch, default: []].insert(current.key)
                }
                courses[root] = line
            }
            for key in readings {
                lines[branch, default: [:]][key] = reached[key].flatMap { courses[$0] }
            }
        }
        self.lines = lines
    }
    
    // MARK: - Public
    // MARK: - Private
}
