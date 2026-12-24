//
//  StageCounter.swift
//  Akasha
//

/// Counts the bounds on stages at the shape phase: an entity has at most one start of a first stage, and at most one
/// start in one event, as a stage is named by the event of its start. A stop may be continued by any number of starts.
/// In a world with branches the starts are counted in each branch over the events that hold there, and the reasons name
/// the branch.
struct StageCounter {
    // MARK: - Property
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// One reason for each start counted where one of its counts is more than one.
    func reasons(in canon: Canon, copy: WorldCopy) -> [ShapeReason] {
        guard !canon.branches.isEmpty else { return reasons(of: canon.records, branch: .unwritten, copy: copy) }
        
        return canon.branches.flatMap { branch in
            let records = canon.records.filter { $0.event?.holds(in: branch) == true }
            
            return reasons(of: records, branch: .named(branch), copy: copy)
        }
    }
    
    // MARK: - Private
    private func reasons(of records: [CanonRecord], branch: ReasonBranch, copy: WorldCopy) -> [ShapeReason] {
        // By entity, its starts, those of a first stage apart.
        var starts: [String: [(event: String, index: Int, isFirst: Bool)]] = [:]
        for record in records {
            for (index, effect) in (record.event?.effects ?? []).enumerated() {
                guard case let .exists(entity, change) = effect, change.isStart else { continue }
                
                starts[entity, default: []].append((event: record.id, index: index, isFirst: change == .firstStart))
            }
        }
        
        return starts.values.flatMap { starts in
            let firsts = starts.count { $0.isFirst }
            let counts = Dictionary(starts.map { ($0.event, 1) }, uniquingKeysWith: +)
            
            return starts.filter { $0.isFirst && firsts > 1 || counts[$0.event, default: 0] > 1 }.map { start in
                copy.reason(about: start.event, field: "/effects/\(start.index)", problem: .count, branch: branch)
            }
        }
    }
}
