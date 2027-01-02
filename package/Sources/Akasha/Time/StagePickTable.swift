//
//  StagePickTable.swift
//  Akasha
//

/// The pick node in each branch of each reference that may mean more than one stage, made when first read, so every
/// reading of the reference there reads one node: of a reference in an event, by the event and where its record writes
/// it, and of the references read at an instant, one for the entity there, which meets each rule of a proposition that
/// fails over a window, made before or after it. A class, as every reader of one world adds to one table; a search
/// drops the picks at instants and the rules it makes (`scoped(_:)`).
final class StagePickTable {
    // MARK: - Property
    private let table: PointTable
    /// By branch, event and then the reference's JSON Pointer in the event's record.
    private var nodes: [String?: [String: [String: Int]]] = [:]
    /// By branch, event and then the reference's JSON Pointer in the event's record, the pick of the stage it reads out
    /// of world time.
    private var outsideNodes: [String?: [String: [String: Int]]] = [:]
    /// By branch and entity, the pick at each instant read so far, each where it agrees with those before it and meets
    /// the rules made before it.
    private var picks: [String?: [String: [(instant: Int, node: Int, agreement: TimeConstraint)]]] = [:]
    /// By branch, in the order made.
    private var rules: [String?: [WindowRule]] = [:]
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    /// The node of the stage the reference in the event means in `branch`.
    func node(at event: String, field: JSONPointer, in branch: String?) -> Int {
        if let node = nodes[branch]?[event]?[field.text] {
            return node
        }
        
        let node = table.makeNode()
        nodes[branch, default: [:]][event, default: [:]][field.text] = node
        
        return node
    }
    
    /// The node of the stage the reference in the event reads in `branch` where it means its entity out of world time.
    func node(outsideAt event: String, field: JSONPointer, in branch: String?) -> Int {
        if let node = outsideNodes[branch]?[event]?[field.text] {
            return node
        }
        
        let node = table.makeNode()
        outsideNodes[branch, default: [:]][event, default: [:]][field.text] = node
        
        return node
    }
    
    /// The node of the stage a reference to `entity` without `stage` means in `branch` at the instant `instant`, where
    /// it agrees with each pick of the entity read there before it, as a history picks one stage at one instant, and
    /// meets each rule that reads the entity.
    func node(of entity: String, at instant: Int, in branch: String?) -> (node: Int, agreement: TimeConstraint) {
        let known = picks[branch]?[entity] ?? []
        if let found = known.first(where: { $0.instant == instant }) {
            return (node: found.node, agreement: found.agreement)
        }
        
        let node = table.makeNode()
        var agreement = known.reduce(TimeConstraint.always) { agreement, other in
            agreement.and(Self.agreement(instant, node, other.instant, other.node))
        }
        picks[branch, default: [:]][entity, default: []].append((instant: instant, node: node, agreement: agreement))
        // A rule reads picks too, which find this one, made, before it meets the rules.
        for rule in rules[branch] ?? [] where rule.entities.contains(entity) {
            agreement = rule.meeting(instant).constraints.reduce(agreement) { $0.and($1) }
        }
        picks[branch]?[entity]?[known.count].agreement = agreement
        
        return (node: node, agreement: agreement)
    }
    
    /// Whether a pick of the entity is read at an instant of `branch`, or a rule there reads one.
    func isRead(_ entity: String, in branch: String?) -> Bool {
        picks[branch]?[entity] != nil || rules[branch]?.contains { $0.entities.contains(entity) } == true
    }
    
    /// Makes `rule` bind every pick of its entities in `branch`: a pick read later meets it. The rules made before it,
    /// and where each pick read so far meets it.
    func binding(_ rule: WindowRule, in branch: String?) -> (earlier: [WindowRule], met: [DefinitionalForm]) {
        let earlier = rules[branch] ?? []
        let known = rule.entities.sorted().flatMap { picks[branch]?[$0] ?? [] }.map(\.instant)
        rules[branch, default: []].append(rule)
        var seen = Set<Int>()
        
        return (earlier: earlier, met: known.filter { seen.insert($0).inserted }.map(rule.meeting))
    }
    
    /// What `read` gives, the picks at instants it reads and the rules it makes made for it alone: the table keeps
    /// those made before.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        let outer = (picks: picks, rules: rules)
        defer {
            picks = outer.picks
            rules = outer.rules
        }
        
        return try read()
    }
    
    // MARK: - Private
    /// That two picks agree: their instants differ, or they are one instant and one stage. The alternatives exclude
    /// each other, so where the bounds order the two instants one alone is left.
    private static func agreement(_ instant: Int, _ node: Int, _ other: Int, _ otherNode: Int) -> TimeConstraint {
        TimeConstraint(alternatives: [
            [.difference(from: instant, to: other, most: Bound(0, isStrict: true))],
            [.difference(from: other, to: instant, most: Bound(0, isStrict: true))],
            [
                .difference(from: instant, to: other, most: Bound(0)),
                .difference(from: other, to: instant, most: Bound(0)),
                .difference(from: node, to: otherNode, most: Bound(0)),
                .difference(from: otherNode, to: node, most: Bound(0))
            ]
        ])
    }
}
