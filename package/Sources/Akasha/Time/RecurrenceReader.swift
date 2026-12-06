//
//  RecurrenceReader.swift
//  Akasha
//

/// Reads the time constraints of recurrences and of their occurrences. A recurrence places its first point by `first`
/// and holds a gate node at 0. An occurrence's start lies in the window of some occurrence and, with `until`, not
/// after `until`'s point, or else the gate lies after 0: dropping the recurrence frees the gate, so the constraint is
/// one the occurrence and the recurrence make together.
struct RecurrenceReader {
    // MARK: - Property
    private let table: PointTable
    private let reader: TimeFormReader
    private let recurrences: [String: Recurrence]
    /// By recurrence, the node its record holds at 0.
    private let gates: [String: Int]
    /// By recurrence of one span, the granules its windows are read from, which every occurrence shares; those a range
    /// offset places are read for each occurrence, as each may lie in the windows of another of them.
    private let shared: [String: RecurrenceGranules]
    
    // MARK: - Initializer
    init(canon: Canon, table: PointTable, reader: TimeFormReader) {
        var recurrences: [String: Recurrence] = [:]
        var gates: [String: Int] = [:]
        var shared: [String: RecurrenceGranules] = [:]
        for record in canon.records {
            guard let recurrence = record.recurrence else { continue }
            
            recurrences[record.id] = recurrence
            gates[record.id] = table.makeNode()
            guard
                recurrence.every.isSingle,
                let granules = try? Self.granules(of: recurrence, id: record.id, table: table, reader: reader),
                granules.conditions.isEmpty
            else {
                continue
            }
            
            shared[record.id] = granules
        }
        
        self.table = table
        self.reader = reader
        self.recurrences = recurrences
        self.gates = gates
        self.shared = shared
    }
    
    // MARK: - Public
    /// The recurrence's own: its first point where `first` places it, its gate at 0, and the granules every occurrence
    /// reads its window from.
    func constraints(of id: String) -> [TimeConstraint] {
        guard let recurrence = recurrences[id], let gate = gates[id] else { return [] }
        
        let first = table.node(.recurrence(id))
        let held: [TimeAtom] = [
            .difference(from: 0, to: gate, most: Bound(0)),
            .difference(from: gate, to: 0, most: Bound(0))
        ]
        
        return [
            TimeConstraint(reader.windows(of: recurrence.first, for: first).flatMap { $0.membership(of: first) }),
            TimeConstraint(held + (shared[id]?.definitions ?? []))
        ]
    }
    
    /// That of an occurrence of the recurrence `id` starting at `start`; `nil` where `every` is a range, whose windows
    /// are not read.
    func occurrence(starting start: Int, of id: String) -> TimeConstraint? {
        guard let recurrence = recurrences[id], let gate = gates[id], recurrence.every.isSingle else { return nil }
        
        var held: [TimeFormula] = []
        if let until = recurrence.until {
            held.append(.atom(.difference(from: reader.node(of: until), to: start, most: Bound(0))))
        }
        do {
            if let granules = shared[id] {
                held.append(try windows(of: granules, first: recurrence.first, for: start))
            } else {
                let granules = try Self.granules(of: recurrence, id: id, table: table, reader: reader)
                held.append(Self.all(granules.definitions))
                held.append(try windows(of: granules, first: recurrence.first, for: start))
            }
        } catch {
            held.append(.never)
        }
        
        return TimeConstraint(formula: .any([
            Self.all([.difference(from: gate, to: 0, most: Bound(-1))]),
            .all(held)
        ]))
    }
    
    // MARK: - Private
    /// One alternative for each window: occurrence 0's own where it has one, and one for each residue, where a node
    /// lies a whole number of lengths at or after each granule placed for it, the windows taken in the granules
    /// starting there meet, and the nodes of one residue lie on one lattice from its placed granule. Past
    /// `occurrence_windows`, the residues give way to the start at or after each granule's, as every window lies there.
    private func windows(
        of granules: RecurrenceGranules,
        first: Time,
        for start: Int
    ) throws(TimeOverflow) -> TimeFormula {
        var alternatives: [TimeFormula] = []
        if granules.hasFirstWindow {
            alternatives.append(Self.all(reader.windows(of: first, for: start).flatMap { $0.membership(of: start) }))
        }
        guard
            ResourceLimits.current.allows(granules.windowCount, within: .occurrenceWindows),
            let periodicity = granules.periodicity
        else {
            let after = granules.granules.map { TimeAtom.difference(from: start, to: $0.start, most: Bound(0)) }
            alternatives.append(Self.all(granules.conditions + after))
            
            return .any(alternatives)
        }
        
        let grid = granules.granules[0].frame.grid
        let lattice = Granularity(
            grid: grid,
            unit: .cycle(level: grid.levelCount - 1, per: periodicity.length / grid.tick, startIndex: 0)
        )
        let length = try periodicity.length.negated()
        for (residue, starts) in granules.starts.enumerated() {
            // Occurrence 0 has its own window, so residue 0 starts a length on.
            let least = residue == 0 && granules.hasFirstWindow ? length : 0
            var atoms = granules.conditions
            var lead: (placed: Int, node: Int)?
            for (granule, placed) in zip(granules.granules, starts) {
                let node = table.makeNode()
                atoms += [
                    .alignment(node: node, origin: placed, lattice),
                    .difference(from: node, to: placed, most: Bound(least)),
                    .alignment(node: node, origin: granule.frame.origin, granule.granularity)
                ]
                if let lead {
                    atoms.append(.link(DifferenceLink(
                        from: placed,
                        to: node,
                        baseFrom: lead.placed,
                        baseTo: lead.node,
                        range: DistanceRange(least: Bound(0), most: Bound(0))
                    )))
                } else {
                    lead = (placed: placed, node: node)
                }
                atoms += try reader.window(of: granule, at: node).membership(of: start)
            }
            alternatives.append(Self.all(atoms))
        }
        
        return .any(alternatives)
    }
    
    /// The granules the windows of `recurrence`'s occurrences are read from, with those placed for each residue.
    private static func granules(
        of recurrence: Recurrence,
        id: String,
        table: PointTable,
        reader: TimeFormReader
    ) throws(TimeOverflow) -> RecurrenceGranules {
        let span = recurrence.every.least
        var granules: [FormGranule] = []
        for form in recurrence.first.forms {
            if let granule = try reader.granule(of: form, atOrAfterUnitOf: span) {
                granules.append(granule)
            }
        }
        let hasFirstWindow = granules.count < recurrence.first.forms.count
        if granules.isEmpty {
            granules = [try reader.granule(holding: table.node(.recurrence(id)), inUnitOf: span)]
        }
        let grid = granules[0].frame.grid
        let measure = try SpanMeasure(span, in: grid, isOrdinal: false)
        var definitions = granules.flatMap(\.definitions)
        let periodicity = try? Self.periodicity(of: measure, in: grid, reading: granules, reader: reader)
        let windowCount = periodicity.flatMap { try? $0.count.adding(hasFirstWindow ? 1 : 0) } ?? .max
        guard let periodicity, windowCount <= ResourceLimits.current[.occurrenceWindows] else {
            return RecurrenceGranules(
                granules: granules,
                hasFirstWindow: hasFirstWindow,
                windowCount: windowCount,
                periodicity: nil,
                starts: [],
                definitions: definitions
            )
        }
        
        var starts = [granules.map(\.start)]
        for residue in 1..<periodicity.count {
            let multiplied = try measure.multiplied(by: residue)
            var placed: [Int] = []
            for granule in granules {
                let held = try reader.granule(placing: multiplied, .after, from: granule)
                placed.append(held.start)
                definitions += held.atoms
            }
            starts.append(placed)
        }
        
        return RecurrenceGranules(
            granules: granules,
            hasFirstWindow: hasFirstWindow,
            windowCount: windowCount,
            periodicity: periodicity,
            starts: starts,
            definitions: definitions
        )
    }
    
    /// That of `measure`, made common with each granularity a window from `granules` reads: its own unit's and those of
    /// its part list.
    private static func periodicity(
        of measure: SpanMeasure,
        in grid: CalendarGrid,
        reading granules: [FormGranule],
        reader: TimeFormReader
    ) throws(TimeOverflow) -> Periodicity {
        var periodicity = try Periodicity(measure, in: grid)
        for granule in granules {
            periodicity = try periodicity.common(with: granule.granularity)
            for granularity in try reader.granularities(of: granule) {
                periodicity = try periodicity.common(with: granularity)
            }
        }
        
        return periodicity
    }
    
    private static func all(_ atoms: [TimeAtom]) -> TimeFormula {
        .all(atoms.map { .atom($0) })
    }
}
