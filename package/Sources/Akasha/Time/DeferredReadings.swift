//
//  DeferredReadings.swift
//  Akasha
//

/// What reads where a position leads into a loose place, put off until some reading asks what a place in it contains,
/// or, beside one that asks what a place adrift contains, whether a place it may be kept from by a trip's time does not
/// contain something. Where none does, a history that has a position there has one elsewhere to the same end, so the
/// reading is taken as false.
/// Records leave theirs open for the questions beside them to ask. A class, as every reader of one world shares it.
final class DeferredReadings {
    // MARK: - Property
    private let containment: PlaceContainment
    private let table: PointTable
    /// The loose places some reading asks what they, or a place in them, contain.
    private var asked: Set<String> = []
    /// Those some reading asks whether they are kept out of a place, which count where `isAdriftAsked`. What is asked
    /// for so alone is read last, as few searches need it.
    private var askedOut: Set<String> = []
    /// Whether some reading asks what a place adrift contains (`PlaceContainment.isAdrift(_:)`).
    private var isAdriftAsked = false
    /// The readings put off, in the order first read.
    private var readings: [DeferredReading] = []
    /// By record, branch and name, the reading of it.
    private var numbers: [[String?]: Int] = [:]
    /// By branch and name, the node the two sides of it share, true where the one may hold and false where the other.
    private var sides: [[String?]: Int] = [:]
    /// By record, `nil` for a question's, and branch, the definitions its readings there share, which name nothing by
    /// branch: those read in one scope alone, as what one adds is held there alone.
    private var definitions: [[String?]: TruthDefinitions] = [:]
    /// By branch and place, the loose places that may be kept from it.
    private var kept: [[String?]: Set<String>] = [:]
    /// The record whose constraints are read; `nil` for a question's.
    private var record: String?
    /// Whether every reading counts as asked, as where it matters which histories are left. None is put off then.
    private var isExhaustive = false
    
    /// The constraints of the readings asked for, those they ask for in turn among them, and every other's node false,
    /// by the record they are read for, at `nil` those of a question's.
    var constraints: [String?: [TimeConstraint]] {
        readAsked()
        
        return closed
    }
    
    /// The constraints of the readings read so far, and every other's node false.
    private var closed: [String?: [TimeConstraint]] {
        byRecord { reading in
            reading.constraints.map { [reading.exclusion] + $0 } ?? reading.unasked
        }
    }
    
    /// The constraints of the readings read so far, and the node false of every other that is not asked for.
    private var open: [String?: [TimeConstraint]] {
        byRecord { isAsked($0) ? [$0.exclusion] + ($0.constraints ?? []) : $0.unasked }
    }
    
    // MARK: - Initializer
    init(containment: PlaceContainment, table: PointTable) {
        self.containment = containment
        self.table = table
    }
    
    // MARK: - Public
    /// Notes that a reading asks whether a position lies in `place`.
    func ask(_ place: String) {
        asked.formUnion(containment.looseContainers(of: place))
        isAdriftAsked = isAdriftAsked || containment.isAdrift(place)
    }
    
    /// Notes that a reading asks in `branch` whether a position does not lie in `place`. One moved out of a loose
    /// place, to where that lies, keeps that true, but for the loose places `kept` gives, read once for each branch
    /// and place: those that may be out of `place` where the place they lie at is in it.
    func ask(looseKeptFrom place: String, in branch: String?, _ kept: () -> Set<String>) {
        let loose = self.kept[[branch, place]] ?? kept()
        self.kept[[branch, place]] = loose
        askedOut.formUnion(loose)
    }
    
    /// Where what `read` gives for a position in the loose place `loose` holds in `branch`, through a truth node, one
    /// for `name` and side: one of `definitions`, those of the reading that comes to it, where none is put off.
    func truth(
        in loose: String,
        named name: [String],
        isNegated: Bool,
        branch: String?,
        into definitions: TruthDefinitions,
        of read: @escaping (TruthDefinitions) -> TimeConstraint
    ) -> TimeConstraint {
        let side = isNegated ? "failing" : "holding"
        guard !isExhaustive else { return definitions.truth(named: ["in", side] + name) { read(definitions) } }
        
        let index = number(named: [side] + name, in: branch) {
            let node = table.makeNode()
            let isFalse = ChoiceTable.truth(of: node, isNegated: true)
            let shared = sides[[branch] + name] ?? table.makeNode()
            sides[[branch] + name] = shared
            let exclusion = isFalse.or(ChoiceTable.truth(of: shared, isNegated: isNegated)).formula
            
            return DeferredReading(
                place: loose,
                record: record,
                branch: branch,
                node: node,
                exclusion: TimeConstraint(formula: exclusion, defined: [node, shared])
            ) { definitions in
                definitions.constraints { definitions.define(node, as: read(definitions)) }
            }
        }
        
        return ChoiceTable.truth(of: readings[index].node ?? 0, isNegated: false)
    }
    
    /// Holds what `read` gives in `branch` where a position in the loose place `loose` is asked for, once for `name`:
    /// in `definitions`, those of the reading that comes to it, where none is put off.
    func hold(
        in loose: String,
        named name: [String],
        branch: String?,
        into definitions: TruthDefinitions,
        _ read: @escaping () -> [TimeConstraint]
    ) {
        guard !isExhaustive else { return definitions.hold(read(), named: name) }
        
        _ = number(named: name, in: branch) {
            DeferredReading(place: loose, record: record, branch: branch, node: nil) { _ in read() }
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
            guard readings.contains(where: isUnread) else { return search(closed) }
            
            // What stops one of these at a limit is settled by the searches after it.
            let limits = ResourceLimits.current
            guard limits.disregarding(where: { _ in true }, { witness(closed) }) != .found else { return .found }
            guard limits.disregarding(where: { _ in true }, { search(open) }) != .empty else { return .empty }
            
            readLayer()
        }
    }
    
    /// By record, the constraints of the readings the records themselves ask for, which are put off no longer, and
    /// what closes the others where no question asks for them.
    func settle() -> [String: (asked: [TimeConstraint], closing: [TimeConstraint])] {
        readAsked()
        var settled: [String: (asked: [TimeConstraint], closing: [TimeConstraint])] = [:]
        for reading in readings {
            guard let record = reading.record else { continue }
            
            let asked = reading.constraints.map { [reading.exclusion] + $0 }
            settled[record, default: (asked: [], closing: [])].asked += asked ?? []
            settled[record]?.closing += asked == nil ? reading.unasked : []
        }
        readings.removeAll { $0.constraints != nil }
        numbers = [:]
        definitions = [:]
        
        return settled
    }
    
    /// What `read` gives, the readings it puts off and what it asks for forgotten after it. With `isExhaustive`, each
    /// reading counts as asked for.
    func scoped<Result>(isExhaustive: Bool, _ read: () throws -> Result) rethrows -> Result {
        let outer = (readings: readings, numbers: numbers, sides: sides, isExhaustive: self.isExhaustive)
        let outerAsked = (within: asked, out: askedOut, isAdrift: isAdriftAsked)
        let outerDefinitions = definitions
        definitions = [:]
        self.isExhaustive = isExhaustive
        defer {
            asked = outerAsked.within
            askedOut = outerAsked.out
            isAdriftAsked = outerAsked.isAdrift
            readings = outer.readings
            numbers = outer.numbers
            sides = outer.sides
            definitions = outerDefinitions
            self.isExhaustive = outer.isExhaustive
        }
        
        return try read()
    }
    
    // MARK: - Private
    /// What `read` gives of the readings, by the record each is read for.
    private func byRecord(_ read: (DeferredReading) -> [TimeConstraint]) -> [String?: [TimeConstraint]] {
        readings.reduce(into: [:]) { $0[$1.record, default: []] += read($1) }
    }
    
    /// The number of the reading named `name` in `branch`, that `make` makes where there is none. Each record's are
    /// its own, as a refusal reads some records without the others.
    private func number(named name: [String], in branch: String?, _ make: () -> DeferredReading) -> Int {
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
        isExhaustive || asked.contains(reading.place) || isAdriftAsked && askedOut.contains(reading.place)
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
        while readings.contains(where: isUnread) {
            readLayer()
        }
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
        let sharers = [record, readings[index].branch]
        let shared = definitions[sharers] ?? TruthDefinitions(table: table)
        definitions[sharers] = shared
        let constraints = readings[index].read(shared)
        readings[index].constraints = constraints
    }
}
