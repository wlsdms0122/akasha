//
//  DeferredReadings.swift
//  Akasha
//

/// What reads where a position leads into a loose place, put off until some reading asks what a place in it contains.
/// Where none does, what lies in the loose place may as well lie where that lies, but where the time of a trip keeps
/// the loose place out of one that a reading asks to contain nothing: a position there says something then alone.
/// Records leave theirs open for the questions beside them to ask. A class, as every reader of one world shares it.
final class DeferredReadings {
    // MARK: - Property
    private let containment: PlaceContainment
    private let table: PointTable
    /// The loose places some reading asks what they, or a place in them, contain.
    private var asked: Set<String> = []
    /// What may keep loose places out of a place some reading asks not to contain something, in the order first read,
    /// each once by branch, place, entity and instant.
    private var keepings: [LooseKeeping] = []
    /// The names of `keepings`.
    private var keepingNames: Set<[String?]> = []
    /// By branch, place and instant, the loose places kept out of the place then in some history of the records. Kept
    /// past a scope, as `mayMeet`: it is said of the records alone, and no two nodes have one number.
    private var keptFrom: [[String?]: Set<String>] = [:]
    /// By branch, loose place, instant and entity, the numbers of those of the entity among the first `count` of
    /// `keepings` that may keep the loose place out then, one for each place it is kept out of.
    private var ways: [[String?]: (count: Int, numbers: [Int])] = [:]
    /// By two instants, whether they are one in some history of the records.
    private var mayMeet: [[Int]: Bool] = [:]
    /// By record, branch, loose place, place and instant, where the loose place is kept out of the place then.
    private var kept: [[String?]: TimeConstraint] = [:]
    /// By record, what the readings in `kept` define.
    private var keptDefinitions: [String?: [BranchedConstraint]] = [:]
    /// The readings put off, in the order first read.
    private var readings: [DeferredReading] = []
    /// By record, branch, loose place and instant, those whose position is read there: what binds a position there is
    /// read wherever a node there is, whichever of them that is read for.
    private var entities: [[String?]: Set<String>] = [:]
    /// By record, branch and name, the reading of it.
    private var numbers: [[String?]: Int] = [:]
    /// By branch and name, the node the two sides of it share, true where the one may hold and false where the other.
    private var sides: [[String?]: Int] = [:]
    /// By record, `nil` for a question's, and branch, the definitions its readings there share, which name nothing by
    /// branch: those read in one scope alone, as what one adds is held there alone.
    private var definitions: [[String?]: TruthDefinitions] = [:]
    /// The record whose constraints are read; `nil` for a question's.
    private var record: String?
    /// Whether every reading counts as asked, as where it matters which histories are left. None is put off then.
    private var isExhaustive = false
    /// Whether no history of the records meets the constraints; `nil` until the records are read.
    private var isRuledOut: (([TimeConstraint]) -> Bool)?
    /// Whether every record is searched, so that what no history of them has need not be read.
    private var isWhole = false
    /// What reads apart from the reading it is in, leaving nothing behind.
    private let apart: (() -> Void) -> Void
    
    /// The constraints of the readings asked for, those they ask for in turn among them, and every other's node false,
    /// by the record they are read for, at `nil` those of a question's.
    var constraints: [String?: [TimeConstraint]] {
        readAsked()
        
        return Self.constraints(of: closed)
    }
    
    /// How many `entities` hold, each counted wherever it is.
    private var entityCount: Int {
        entities.reduce(0) { $0 + $1.value.count }
    }
    
    /// The constraints of the readings read so far, and every other's node false.
    private var closed: [String?: [BranchedConstraint]] {
        byRecord { reading in
            reading.constraints.map { [reading.exclusion] + $0 + keeping(reading) } ?? reading.unasked
        }
    }
    
    /// The constraints of the readings read so far, and the node false of every other that is not asked for.
    private var open: [String?: [BranchedConstraint]] {
        byRecord { isAsked($0) ? [$0.exclusion] + ($0.constraints ?? []) + keeping($0) : $0.unasked }
    }
    
    // MARK: - Initializer
    init(containment: PlaceContainment, table: PointTable, apart: @escaping (() -> Void) -> Void = { $0() }) {
        self.containment = containment
        self.table = table
        self.apart = apart
    }
    
    // MARK: - Public
    /// Notes that a reading asks whether a position lies in `place`.
    func ask(_ place: String) {
        asked.formUnion(containment.looseContainers(of: place))
    }
    
    /// Notes that a reading asks in `branch` whether the position of `entity` does not lie in `place` at the instant
    /// `node`. Moved out of a loose place, to where that lies, it keeps that true, but for a loose place that is out of
    /// `place` then though it lies in it: `keeping` gives, once for each branch, place, entity and instant, those that
    /// may be, and reads what keeps one out.
    func ask(
        out place: String,
        of entity: String,
        at node: Int,
        in branch: String?,
        _ keeping: () -> (loose: Set<String>, read: (String, Int, TruthDefinitions) -> TimeConstraint)
    ) {
        guard keepingNames.insert([branch, place, entity, String(node)]).inserted else { return }
        
        let (loose, read) = keeping()
        keepings.append(
            LooseKeeping(place: place, entity: entity, node: node, branch: branch, loose: loose, read: read)
        )
    }
    
    /// Where what `read` gives for a position in the loose place `loose` holds in `branch`, through a truth node, one
    /// for `name` and side: one of `definitions`, those of the reading that comes to it, where none is put off. It is
    /// the position of `entity`, one of those read through the node.
    func truth(
        in loose: String,
        named name: [String],
        by entity: String,
        at instant: Int,
        isNegated: Bool,
        isGrounded: Bool,
        branch: String?,
        into definitions: TruthDefinitions,
        of read: @escaping (TruthDefinitions) -> TimeConstraint
    ) -> TimeConstraint {
        let side = isNegated ? "failing" : "holding"
        guard !isExhaustive else {
            return definitions.truth(named: ["in", side] + name, isGrounded: isGrounded) { read(definitions) }
        }
        
        let index = number(named: [side] + name, by: entity, in: loose, at: instant, branch: branch) {
            let node = table.makeNode()
            let isFalse = ChoiceTable.truth(of: node, isNegated: true)
            let shared = sides[[branch] + name] ?? table.makeNode()
            sides[[branch] + name] = shared
            let exclusion = isFalse.or(ChoiceTable.truth(of: shared, isNegated: isNegated)).formula
            
            return DeferredReading(
                place: loose,
                record: record,
                branch: branch,
                instant: instant,
                node: node,
                exclusion: TimeConstraint(formula: exclusion, defined: [node, shared])
            ) { definitions in
                definitions.constraints {
                    definitions.define(node, isGrounded: isGrounded) { read(definitions) }
                }
            }
        }
        
        return definitions.truth(of: readings[index].node ?? 0, isGrounded: isGrounded)
    }
    
    /// Holds what `read` gives in `branch` where a position of `entity` in the loose place `loose` is asked for, once
    /// for `name`: in `definitions`, those of the reading that comes to it, where none is put off.
    func hold(
        in loose: String,
        named name: [String],
        by entity: String,
        at instant: Int,
        branch: String?,
        into definitions: TruthDefinitions,
        _ read: @escaping () -> [TimeConstraint]
    ) {
        guard !isExhaustive else { return definitions.hold(read(), named: name) }
        
        _ = number(named: name, by: entity, in: loose, at: instant, branch: branch) {
            DeferredReading(place: loose, record: record, branch: branch, instant: instant, node: nil) { _ in read() }
        }
    }
    
    /// What `read` gives, the readings it puts off being the record's.
    func reading<Result>(record id: String, _ read: () -> Result) -> Result {
        record = id
        defer { record = nil }
        
        return read()
    }
    
    /// What `search` finds with the constraints of the readings asked for added, which are read a layer at a time, as
    /// most searches need few of them. With the nodes of those not read yet left open to either value none left means
    /// none of the whole, and with them false a placement is one of the whole: `witness` searches for one alone.
    func outcome(
        of search: ([String?: [TimeConstraint]]) -> SearchOutcome,
        witnessedBy witness: ([String?: [TimeConstraint]]) -> SearchOutcome
    ) -> SearchOutcome {
        while true {
            readBinding()
            readKept()
            let closed = Self.constraints(of: closed)
            guard readings.contains(where: isUnread) else { return search(closed) }
            
            // What stops one of these at a limit is settled by the searches after it.
            let limits = ResourceLimits.current
            guard limits.disregarding(where: { _ in true }, { witness(closed) }) != .found else { return .found }
            let left = limits.disregarding(where: { _ in true }) { search(Self.constraints(of: open)) }
            guard left != .empty else { return .empty }
            
            readLayer()
        }
    }
    
    /// By record, the constraints of the readings the records themselves ask for by what a place contains, which are
    /// put off no longer.
    func settle() -> [String: [BranchedConstraint]] {
        while readings.contains(where: isUnreadWithin) {
            readLayer()
        }
        let settled = readings.filter { asked.contains($0.place) }
        let left = readings.indices.filter { !asked.contains(readings[$0].place) }
        let moved = Dictionary(uniqueKeysWithValues: left.enumerated().map { ($0.element, $0.offset) })
        numbers = numbers.compactMapValues { moved[$0] }
        readings = left.map { readings[$0] }
        
        return settled.reduce(into: [:]) { result, reading in
            guard let record = reading.record else { return }
            
            result[record, default: []] += ([reading.exclusion] + (reading.constraints ?? [])).map { constraint in
                BranchedConstraint(constraint, in: reading.branch)
            }
        }
    }
    
    /// By record, what closes the readings the records leave put off where no question asks for more, in the histories
    /// of them all. What `isRuledOut` rules out in each of these is not read, here or where a question reads.
    func closing(rulingOut isRuledOut: @escaping ([TimeConstraint]) -> Bool) -> [String: [BranchedConstraint]] {
        self.isRuledOut = isRuledOut
        
        return closing(isWhole: true)
    }
    
    /// By record, what closes the readings the records leave put off where no question asks for more: with `isWhole`,
    /// in the histories of them all, and else in those of any of them alone too.
    func closing(isWhole: Bool) -> [String: [BranchedConstraint]] {
        let outer = self.isWhole
        defer {
            self.isWhole = outer
            ways = [:]
        }
        self.isWhole = isWhole
        ways = [:]
        readAsked()
        var closing: [String: [BranchedConstraint]] = [:]
        for case let (record?, constraints) in closed {
            closing[record] = constraints
        }
        
        return closing
    }
    
    /// What `read` gives, the readings it puts off and what it asks for forgotten after it. With `isExhaustive`, each
    /// reading counts as asked for. With `isWhole`, what no history of the records has is not read.
    func scoped<Result>(
        isExhaustive: Bool,
        isWhole: Bool = false,
        _ read: () throws -> Result
    ) rethrows -> Result {
        let outer = (readings: readings, numbers: numbers, sides: sides, isExhaustive: self.isExhaustive)
        let outerEntities = entities
        let outerAsked = (within: asked, keepings: keepings, names: keepingNames, isWhole: self.isWhole)
        let outerKept = (read: kept, definitions: keptDefinitions, ways: ways)
        let outerDefinitions = definitions
        definitions = [:]
        self.isExhaustive = isExhaustive
        self.isWhole = isWhole
        ways = [:]
        defer {
            asked = outerAsked.within
            self.isWhole = outerAsked.isWhole
            ways = outerKept.ways
            keepings = outerAsked.keepings
            keepingNames = outerAsked.names
            kept = outerKept.read
            keptDefinitions = outerKept.definitions
            readings = outer.readings
            entities = outerEntities
            numbers = outer.numbers
            sides = outer.sides
            definitions = outerDefinitions
            self.isExhaustive = outer.isExhaustive
        }
        
        return try read()
    }
    
    // MARK: - Private
    private static func constraints(of read: [String?: [BranchedConstraint]]) -> [String?: [TimeConstraint]] {
        read.mapValues { $0.map(\.constraint) }
    }
    
    /// That the two nodes are one instant.
    private static func isSame(_ node: Int, _ other: Int) -> TimeConstraint {
        guard node != other else { return .always }
        
        return TimeConstraint([
            .difference(from: node, to: other, most: Bound(0)),
            .difference(from: other, to: node, most: Bound(0))
        ])
    }
    
    /// What `read` gives of the readings, by the record each is read for, and what those in `kept` define.
    private func byRecord(_ read: (DeferredReading) -> [TimeConstraint]) -> [String?: [BranchedConstraint]] {
        readings.reduce(into: keptDefinitions) { result, reading in
            result[reading.record, default: []] += read(reading).map { BranchedConstraint($0, in: reading.branch) }
        }
    }
    
    /// That the node of a reading in a loose place asked for by what no place contains alone is true only where that
    /// place is kept out of one at the instant read (`ask(out:at:in:_:)`). One asked for at another instant is read at
    /// this one too, as it is asked for here where the two are one.
    private func keeping(_ reading: DeferredReading) -> [TimeConstraint] {
        guard !isExhaustive, !asked.contains(reading.place), let node = reading.node else { return [] }
        
        var result = ChoiceTable.truth(of: node, isNegated: true)
        for number in ways(keepingOut: reading) {
            guard let condition = kept[name(of: reading, keptFrom: keepings[number].place)] else { continue }
            
            result = result.or(condition)
        }
        
        return [TimeConstraint(formula: result.formula, defined: [node])]
    }
    
    /// The number of the reading named `name`, that `make` makes where there is none, with `entity` among those whose
    /// position is read in the loose place then. Each record's are its own, as a refusal reads some records without the
    /// others.
    private func number(
        named name: [String],
        by entity: String,
        in loose: String,
        at instant: Int,
        branch: String?,
        _ make: () -> DeferredReading
    ) -> Int {
        entities[[record, branch, loose, String(instant)], default: []].insert(entity)
        let name = [record, branch] + name
        if let number = numbers[name] {
            return number
        }
        
        numbers[name] = readings.count
        readings.append(make())
        
        return readings.count - 1
    }
    
    /// Whether the reading is asked for.
    private func isAsked(_ reading: DeferredReading) -> Bool {
        isExhaustive || asked.contains(reading.place) || !ways(keepingOut: reading).isEmpty
    }
    
    /// Whether the reading is asked for and not read yet.
    private func isUnread(_ reading: DeferredReading) -> Bool {
        reading.constraints == nil && isAsked(reading)
    }
    
    /// Whether the reading is not read yet and asked for by what a place contains.
    private func isUnreadWithin(_ reading: DeferredReading) -> Bool {
        reading.constraints == nil && asked.contains(reading.place)
    }
    
    /// Reads each reading asked for and not read yet, until those ask for no other.
    private func readAsked() {
        readKept()
        while readings.contains(where: isUnread) {
            readLayer()
            readKept()
        }
    }
    
    /// Reads what keeps out the loose place of each reading with a node that is not asked for by what a place contains,
    /// for the record and the branch of that reading.
    private func readKept() {
        guard !isExhaustive else { return }
        
        let outer = record
        defer { record = outer }
        var index = 0
        while index < readings.count {
            let reading = readings[index]
            index += 1
            guard reading.node != nil, !asked.contains(reading.place) else { continue }
            
            for number in ways(keepingOut: reading) {
                let name = name(of: reading, keptFrom: keepings[number].place)
                guard kept[name] == nil else { continue }
                
                let shared = shared(by: [reading.record, reading.branch])
                let known = (keepings: keepings.count, entities: entityCount)
                var condition = TimeConstraint.never
                record = reading.record
                let defined = shared.constraints {
                    condition = keepings[number].read(reading.place, reading.instant, shared)
                }
                keptDefinitions[record, default: []] += defined.map { BranchedConstraint($0, in: reading.branch) }
                kept[name] = condition
                // What it asks for may keep out the place of a reading passed before.
                index = (keepings.count, entityCount) == known ? index : 0
            }
        }
    }
    
    /// Names where the reading's loose place is kept out of `place` at the instant it reads.
    private func name(of reading: DeferredReading, keptFrom place: String) -> [String?] {
        [reading.record, reading.branch, reading.place, place, String(reading.instant)]
    }
    
    /// The numbers of those of `keepings` that may keep the reading's loose place out at the instant it reads, one for
    /// each place it is kept out of.
    private func ways(keepingOut reading: DeferredReading) -> [Int] {
        let entities = entities[[reading.record, reading.branch, reading.place, String(reading.instant)]] ?? []
        guard entities.count > 1 else {
            return entities.first.map { ways(keepingOut: reading, of: $0) } ?? []
        }
        
        var places: Set<String> = []
        
        return entities.sorted().flatMap { entity in
            ways(keepingOut: reading, of: entity).filter { places.insert(keepings[$0].place).inserted }
        }
    }
    
    /// Those that ask for the position of `entity`.
    private func ways(keepingOut reading: DeferredReading, of entity: String) -> [Int] {
        let name = [reading.branch, reading.place, String(reading.instant), entity]
        var known = ways[name] ?? (count: 0, numbers: [])
        guard known.count < keepings.count else { return known.numbers }
        
        let added = (known.count..<keepings.count).filter { number in
            keepings[number].entity == entity
                && keepings[number].branch == reading.branch
                && keepings[number].loose.contains(reading.place)
        }
        var places = Set(known.numbers.map { keepings[$0].place })
        // One asked for at the very instant needs no search for whether two are one.
        for isHere in [true, false] {
            for number in added where (keepings[number].node == reading.instant) == isHere {
                let place = keepings[number].place
                guard
                    !places.contains(place),
                    mayMeet(reading.instant, keepings[number].node),
                    loose(keptBy: number, at: reading.instant).contains(reading.place)
                else {
                    continue
                }
                
                places.insert(place)
                known.numbers.append(number)
            }
        }
        known.count = keepings.count
        ways[name] = known
        
        return known.numbers
    }
    
    /// The loose places kept out of the place of the numbered one of `keepings` at `instant` in some history of the
    /// records.
    private func loose(keptBy number: Int, at instant: Int) -> Set<String> {
        let keeping = keepings[number]
        guard isWhole, let isRuledOut else { return keeping.loose }
        
        let name = [keeping.branch, keeping.place, String(instant)]
        if let known = keptFrom[name] {
            return known
        }
        
        var result: Set<String> = []
        apart {
            scoped(isExhaustive: false) {
                let definitions = TruthDefinitions(table: table)
                // Those with one stay between them are kept out alike.
                var known: [TimeConstraint: Bool] = [:]
                for loose in keeping.loose.sorted() {
                    let condition = keeping.read(loose, instant, definitions)
                    let isKept = known[condition] ?? !isRuledOut(definitions.constraints + [condition])
                    known[condition] = isKept
                    if isKept {
                        result.insert(loose)
                    }
                }
            }
        }
        keptFrom[name] = result
        
        return result
    }
    
    /// Whether the two nodes are one instant in some history of the records.
    private func mayMeet(_ node: Int, _ other: Int) -> Bool {
        guard node != other, isWhole, let isRuledOut else { return true }
        
        let name = [node, other].sorted()
        let mayMeet = mayMeet[name] ?? !isRuledOut([Self.isSame(node, other)])
        self.mayMeet[name] = mayMeet
        
        return mayMeet
    }
    
    /// The definitions the readings of a record in a branch share.
    private func shared(by sharers: [String?]) -> TruthDefinitions {
        let shared = definitions[sharers] ?? TruthDefinitions(table: table)
        definitions[sharers] = shared
        
        return shared
    }
    
    /// Reads each reading not read yet that is there now and asked for by what a place contains, or, where there is
    /// none, each other asked for.
    private func readLayer() {
        let isWithin = readings.contains(where: isUnreadWithin)
        for index in readings.indices where isWithin ? isUnreadWithin(readings[index]) : isUnread(readings[index]) {
            read(at: index)
        }
    }
    
    /// Reads each reading asked for that stands for no node, as nothing says where it is left out, but those in a place
    /// asked for by what no place contains alone, until a node of it is read: a position there says nothing before.
    private func readBinding() {
        let begun = asked.union(readings.filter { $0.node != nil && $0.constraints != nil }.map(\.place))
        for index in readings.indices
            where readings[index].node == nil && isUnread(readings[index]) && begun.contains(readings[index].place) {
            read(at: index)
        }
    }
    
    private func read(at index: Int) {
        let outer = record
        defer { record = outer }
        
        record = readings[index].record
        let constraints = readings[index].read(shared(by: [record, readings[index].branch]))
        readings[index].constraints = constraints
    }
}
