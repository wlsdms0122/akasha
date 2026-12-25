//
//  FluentTopicTable.swift
//  Akasha
//

/// The topics an impact's `fluent` reads of an entity in each branch compared: those the records of either world name
/// there (`FluentTopicReader`), and those of each branch joined to it, where a chain of crossings in either world leads
/// from the one to the other, as lines there share what changes and what a history gives. A fluent is joined by the
/// crossings of the entity on whose line it is read, and knowing and believing by those of the one who does.
struct FluentTopicTable {
    // MARK: - Property
    private let worlds: [WorldHistory]
    /// The branches compared; `nil` alone where neither world has any.
    private let branches: [String?]
    /// By branch and entity.
    private let topics: FluentTopicReader.Topics
    /// By branch.
    private let publicEvents: [String?: [String]]
    
    // MARK: - Initializer
    init(before: WorldHistory, after: WorldHistory, branches: [String?]) {
        let worlds = [before, after]
        let named = [
            FluentTopicReader(world: before, other: after.canon),
            FluentTopicReader(world: after, other: before.canon)
        ].map { (topics: $0.topics(), publicEvents: $0.publicEvents()) }
        var topics: FluentTopicReader.Topics = [:]
        var publicEvents: [String?: [String]] = [:]
        for branch in branches {
            for (world, read) in zip(worlds, named) where world.isRead(in: branch) {
                let own = world.ownBranch(branch)
                for (entity, found) in read.topics[own] ?? [:] {
                    let held = topics[branch]?[entity] ?? []
                    topics[branch, default: [:]][entity] = held + found.filter { !held.contains($0) }
                }
                let held = Set(publicEvents[branch] ?? [])
                publicEvents[branch, default: []] += (read.publicEvents[own] ?? []).filter { !held.contains($0) }
            }
        }
        
        self.worlds = worlds
        self.branches = branches
        self.topics = topics
        self.publicEvents = publicEvents
    }
    
    // MARK: - Public
    /// Each topic once, those of the branch before those of the branches joined to it. An event that holds in no branch
    /// the entity's lines there pass through, and that no record there has her know, is known in neither world, so
    /// knowing it is left out.
    func topics(of entity: String, in branch: String?) -> [FluentTopic] {
        var held = topics[branch]?[entity] ?? []
        let passed = passedBranches(from: branch, by: entity)
        var joinedByOwner: [String: Set<String?>] = [:]
        for other in branches where other != branch {
            for topic in topics[other]?[entity] ?? [] where mayBeKnown(topic, by: entity, over: passed) {
                let owner = topic.lineOwner(of: entity)
                let joined = joinedByOwner[owner] ?? joinedBranches(to: branch, by: owner)
                joinedByOwner[owner] = joined
                if joined.contains(other), !held.contains(topic) {
                    held.append(topic)
                }
            }
        }
        var known = Set(held.compactMap { topic -> String? in
            guard case let .event(event) = topic else { return nil }
            
            return event
        })
        for other in branches where passed.contains(other) {
            for event in publicEvents[other] ?? [] where known.insert(event).inserted {
                held.append(.event(event))
            }
        }
        
        return held
    }
    
    // MARK: - Private
    /// Whether lines that pass through `passed` may read the topic with a value other than `false`: knowing an event
    /// only where it holds in one of them or a record holding there names it.
    private func mayBeKnown(_ topic: FluentTopic, by entity: String, over passed: Set<String?>) -> Bool {
        guard case let .event(event) = topic else { return true }
        
        return passed.contains { branch in
            topics[branch]?[entity]?.contains(topic) == true || worlds.contains { world in
                world.isRead(in: branch)
                    && world.canon.record(event)?.event?.holds(in: world.ownBranch(branch)) == true
            }
        }
    }
    
    /// The branches the entity's lines in `branch` pass through in either world, itself among them.
    private func passedBranches(from branch: String?, by entity: String) -> Set<String?> {
        worlds.reduce([branch]) { passed, world in
            guard !world.canon.branches.isEmpty, world.isRead(in: branch) else { return passed }
            
            return passed.union(world.history.map.reading(in: branch).readingsOnLines(of: entity).map(\.branch))
        }
    }
    
    /// The branches a chain of the entity's crossings in either world joins to `branch`, either way, itself among them.
    private func joinedBranches(to branch: String?, by entity: String) -> Set<String?> {
        var groups = branches.map { Set([$0]) }
        for other in branches {
            let passed = passedBranches(from: other, by: entity)
            let joined = groups.filter { !$0.isDisjoint(with: passed) }.reduce(passed) { $0.union($1) }
            groups = groups.filter { $0.isDisjoint(with: passed) } + [joined]
        }
        
        return groups.first { $0.contains(branch) } ?? [branch]
    }
}
