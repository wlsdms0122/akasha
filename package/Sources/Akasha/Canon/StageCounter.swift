//
//  StageCounter.swift
//  Akasha
//

/// Counts what AKASHA-8, Stages and personal time, bounds across records at the shape stage: an entity has at most
/// one start of a first stage. A stop may be continued by any number of starts. In a world with branches the starts
/// are counted in each branch over the events that hold there, and the reasons name the branch (AKASHA-9, Checking).
struct StageCounter {
    // MARK: - Property
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// One reason for each `exists` effect counted where its count is more than one.
    func reasons(in canon: Canon, copy: WorldCopy) -> [ShapeReason] {
        guard !canon.branches.isEmpty else { return reasons(of: canon.records, branch: .unwritten, copy: copy) }
        
        return canon.branches.flatMap { branch in
            let records = canon.records.filter { $0.event?.holds(in: branch) == true }
            
            return reasons(of: records, branch: .named(branch), copy: copy)
        }
    }
    
    // MARK: - Private
    private func reasons(of records: [CanonRecord], branch: ReasonBranch, copy: WorldCopy) -> [ShapeReason] {
        // By entity, a reason for each start of a first stage of it.
        var counted: [String: [ShapeReason]] = [:]
        for record in records {
            for (index, effect) in (record.event?.effects ?? []).enumerated() {
                guard case let .exists(entity, .firstStart) = effect else { continue }
                
                let reason = copy.reason(about: record.id, field: "/effects/\(index)", problem: .count, branch: branch)
                counted[entity, default: []].append(reason)
            }
        }
        
        return counted.values.filter { $0.count > 1 }.flatMap { $0 }
    }
}
