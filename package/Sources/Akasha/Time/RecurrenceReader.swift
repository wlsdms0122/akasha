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
            let granules = Self.granules(of: recurrence, id: record.id, table: table, reader: reader)
            guard granules.conditions.isEmpty else { continue }
            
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
    
    /// That of an occurrence of the recurrence `id` starting at `start`.
    func occurrence(starting start: Int, of id: String) -> TimeConstraint? {
        guard let recurrence = recurrences[id], let gate = gates[id] else { return nil }
        
        var held: [TimeFormula] = []
        if let until = recurrence.until {
            held.append(.atom(.difference(from: reader.node(of: until), to: start, most: Bound(0))))
        }
        if let granules = shared[id] {
            held.append(windows(of: granules, first: recurrence.first, for: start))
        } else {
            let granules = Self.granules(of: recurrence, id: id, table: table, reader: reader)
            held.append(Self.all(granules.definitions))
            held.append(windows(of: granules, first: recurrence.first, for: start))
        }
        
        return TimeConstraint(formula: .any([
            Self.all([.difference(from: gate, to: 0, most: Bound(-1))]),
            .all(held)
        ]))
    }
    
    // MARK: - Private
    /// One alternative for each window: occurrence 0's own where it has one, then one for each residue, where a node
    /// lies a whole number of lengths at or after each granule `least` places for it, the windows taken from there to
    /// the granule as far on from the one `most` places meet, and the nodes of one residue lie on one lattice from its
    /// placed granule. Where the windows widen or narrow instead, one for each window listed and one for the instants
    /// at or after each ray's start. Past `occurrence_windows`, the rays bound the windows left out from outside.
    private func windows(
        of granules: RecurrenceGranules,
        first: Time,
        for start: Int
    ) -> TimeFormula {
        var alternatives: [TimeFormula] = []
        if granules.hasFirstWindow {
            alternatives.append(Self.all(reader.windows(of: first, for: start).flatMap { $0.membership(of: start) }))
        }
        let isListed = ResourceLimits.current.allows(granules.windowCount, within: .occurrenceWindows)
        guard isListed, let periodicity = granules.periodicity else {
            for (starts, ends) in zip(granules.starts, granules.ends) {
                var atoms = granules.conditions
                for (granule, (near, far)) in zip(granules.granules, zip(starts, ends)) {
                    atoms += reader.window(of: granule, from: near, to: far, for: start).membership(of: start)
                }
                alternatives.append(Self.all(atoms))
            }
            if !granules.rays.isEmpty {
                var atoms = granules.conditions
                for (granule, ray) in zip(granules.granules, granules.rays) {
                    atoms += self.atoms(placing: start, atOrAfter: ray, of: granule, isExact: isListed)
                }
                alternatives.append(Self.all(atoms))
            }
            
            return .any(alternatives)
        }
        
        let grid = granules.granules[0].frame.grid
        let lattice = Granularity(
            grid: grid,
            unit: .cycle(level: grid.levelCount - 1, per: periodicity.length / grid.tick, startIndex: 0)
        )
        let length = -periodicity.length
        for (residue, (starts, ends)) in zip(granules.starts, granules.ends).enumerated() {
            // Occurrence 0 has its own window, so residue 0 starts a length on.
            let least: BigInteger = residue == 0 && granules.hasFirstWindow ? length : 0
            var atoms = granules.conditions
            var lead: (placed: Int, node: Int)?
            for (granule, (placed, far)) in zip(granules.granules, zip(starts, ends)) {
                let node = table.makeNode()
                atoms += [
                    .alignment(node: node, origin: placed, lattice),
                    .difference(from: node, to: placed, most: Bound(least)),
                    .alignment(node: node, origin: granule.frame.origin, granule.granularity)
                ]
                if let lead {
                    atoms.append(Self.link(node, from: placed, as: lead.node, from: lead.placed))
                } else {
                    lead = (placed: placed, node: node)
                }
                guard far != placed else {
                    atoms += reader.window(of: granule, at: node).membership(of: start)
                    continue
                }
                
                let last = table.makeNode()
                atoms += [
                    .alignment(node: last, origin: granule.frame.origin, granule.granularity),
                    Self.link(last, from: far, as: node, from: placed)
                ]
                atoms += reader.window(of: granule, from: node, to: last, for: start).membership(of: start)
            }
            alternatives.append(Self.all(atoms))
        }
        
        return .any(alternatives)
    }
    
    /// Holds `point` in the window of `granule`'s form in any granule of its unit starting at or after `ray`, a start
    /// of that unit; where not `isExact`, at or after `ray`, which bounds those windows from outside.
    private func atoms(
        placing point: Int,
        atOrAfter ray: Int,
        of granule: FormGranule,
        isExact: Bool
    ) -> [TimeAtom] {
        guard isExact, granule.part != nil else { return [.difference(from: point, to: ray, most: Bound(0))] }
        
        let node = table.makeNode()
        
        return [
            .alignment(node: node, origin: granule.frame.origin, granule.granularity),
            .difference(from: node, to: ray, most: Bound(0))
        ] + (reader.window(of: granule, at: node).membership(of: point))
    }
    
    /// The granules the windows of `recurrence`'s occurrences are read from, with those placed for each residue or for
    /// each window listed.
    private static func granules(
        of recurrence: Recurrence,
        id: String,
        table: PointTable,
        reader: TimeFormReader
    ) -> RecurrenceGranules {
        var granules: [FormGranule] = []
        for form in recurrence.first.forms {
            if let granule = reader.granule(of: form, atOrAfterUnitOf: recurrence.every.least) {
                granules.append(granule)
            }
        }
        let hasFirstWindow = granules.count < recurrence.first.forms.count
        if granules.isEmpty {
            granules = [reader.granule(holding: table.node(.recurrence(id)), inUnitOf: recurrence.every.least)]
        }
        let grid = granules[0].frame.grid
        let least = SpanMeasure(recurrence.every.least, in: grid, isOrdinal: false)
        let most = SpanMeasure(recurrence.every.most, in: grid, isOrdinal: false)
        let firstListed = hasFirstWindow ? 1 : 0
        let limit = ResourceLimits.current[.occurrenceWindows]
        let leastPeriodicity = Self.periodicity(of: least, in: grid, reading: granules, reader: reader)
        let mostPeriodicity = Self.periodicity(of: most, in: grid, reading: granules, reader: reader)
        let near = leastPeriodicity.matched(to: mostPeriodicity)
        let far = mostPeriodicity.matched(to: leastPeriodicity)
        var definitions = granules.flatMap(\.definitions)
        // Past `occurrence_windows` where no reach is found within it.
        var windowCount = BigInteger(limit) + 1
        var periodicity: Periodicity?
        var starts: [[Int]] = []
        var ends: [[Int]] = []
        var rays = granules.map(\.start)
        if near.length == far.length {
            windowCount = far.count + BigInteger(firstListed)
            if windowCount <= BigInteger(limit) {
                periodicity = far
                rays = []
                for residue in 0..<Int(far.count) {
                    let placed = placing(least, times: residue, from: granules, reader, &definitions)
                    starts.append(placed)
                    if recurrence.every.isSingle {
                        ends.append(placed)
                    } else {
                        ends.append(placing(most, times: residue, from: granules, reader, &definitions))
                    }
                }
            }
        } else {
            // Where the windows widen, from some occurrence on each meets the next, so together they hold every
            // instant from that occurrence's start on; where they narrow, from some occurrence on each is empty.
            let isWidening = near.length < far.length
            let reach = Self.reach(
                least,
                most,
                from: granules,
                count: far.count,
                isWidening: isWidening,
                notBefore: firstListed,
                within: limit
            )
            var listed = reach ?? firstListed
            var ray = isWidening ? reach : nil
            if let reach {
                windowCount = BigInteger(reach + (isWidening ? 1 : 0))
            }
            if windowCount > BigInteger(limit) {
                listed = max(limit - 1, firstListed)
                ray = listed
            }
            for occurrence in firstListed..<listed {
                starts.append(placing(least, times: occurrence, from: granules, reader, &definitions))
                ends.append(placing(most, times: occurrence, from: granules, reader, &definitions))
            }
            rays = []
            if let ray {
                rays = placing(least, times: ray, from: granules, reader, &definitions)
            }
        }
        
        return RecurrenceGranules(
            granules: granules,
            hasFirstWindow: hasFirstWindow,
            windowCount: windowCount,
            periodicity: periodicity,
            starts: starts,
            ends: ends,
            rays: rays,
            definitions: definitions
        )
    }
    
    /// The starts of the granules `measure`, each number times `count`, places after each of `granules`, in their
    /// order: the granules' own where `count` is 0. The atoms placing them are added to `definitions`.
    private static func placing(
        _ measure: SpanMeasure,
        times count: Int,
        from granules: [FormGranule],
        _ reader: TimeFormReader,
        _ definitions: inout [TimeAtom]
    ) -> [Int] {
        guard count > 0 else { return granules.map(\.start) }
        
        let multiplied = measure.multiplied(by: BigInteger(count))
        var starts: [Int] = []
        for granule in granules {
            let held = reader.granule(placing: multiplied, .after, from: granule)
            starts.append(held.start)
            definitions += held.atoms
        }
        
        return starts
    }
    
    /// That of `measure`, made common with each granularity a window from `granules` reads: its own unit's and those of
    /// its part list.
    private static func periodicity(
        of measure: SpanMeasure,
        in grid: CalendarGrid,
        reading granules: [FormGranule],
        reader: TimeFormReader
    ) -> Periodicity {
        var periodicity = Periodicity(measure, in: grid)
        for granule in granules {
            periodicity = periodicity.common(with: granule.granularity)
            for granularity in reader.granularities(of: granule) {
                periodicity = periodicity.common(with: granularity)
            }
        }
        
        return periodicity
    }
    
    /// The first occurrence, not before `first`, from which on the windows from each of `granules` wherever it lies,
    /// each from the granule `least` places to the one `most` places, all meet the next where `isWidening`, and are all
    /// empty where not; `nil` where it is past `limit`. The windows `count` occurrences apart lie a length apart at
    /// each end, the far end's the longer where they widen, so where `count` occurrences in a row do so, all after do.
    private static func reach(
        _ least: SpanMeasure,
        _ most: SpanMeasure,
        from granules: [FormGranule],
        count: BigInteger,
        isWidening: Bool,
        notBefore first: Int,
        within limit: Int
    ) -> Int? {
        var reach = first
        for granule in granules {
            let granularity = granule.granularity
            let places = Self.places(of: granularity)
            var near = places
            var far = places
            var run: BigInteger = 0
            var found: Int?
            var occurrence: BigInteger = 0
            while occurrence < BigInteger(limit) + count {
                let next = Self.placing(least, times: occurrence + 1, after: places, in: granularity)
                var holds = true
                for index in places.indices where holds {
                    guard isWidening else {
                        holds = near[index] > far[index]
                        continue
                    }
                    guard let following = granularity.next(far[index]) else {
                        preconditionFailure("an admitted granule has a next one")
                    }
                    
                    holds = near[index] <= far[index] && next[index] <= following
                }
                run = holds ? run + 1 : 0
                if run == count {
                    found = Int(occurrence + 1 - count)
                    break
                }
                near = next
                far = Self.placing(most, times: occurrence + 1, after: places, in: granularity)
                occurrence += 1
            }
            guard let found else { return nil }
            
            reach = max(reach, found)
        }
        
        return reach
    }
    
    /// The starts of the granules `measure`, each number times `count`, places after each of `starts`, starts of
    /// `granularity`.
    private static func placing(
        _ measure: SpanMeasure,
        times count: BigInteger,
        after starts: [BigInteger],
        in granularity: Granularity
    ) -> [BigInteger] {
        let step = GranuleStep.placement(granularity, keys: measure.multiplied(by: count).keys, direction: .after)
        var placed: [BigInteger] = []
        for start in starts {
            guard let target = step.apply(start) else { preconditionFailure("a placement step has an image") }
            
            placed.append(target)
        }
        
        return placed
    }
    
    /// Starts of `granularity` that stand for all where spans place granules after them. Spans place granules one
    /// granule of the repeating unit (`CalendarGrid.repeatingLevel(through:)`) apart from starts that far apart, so
    /// those in one stand for all, or for a cycle those in its period's common length with it. Below the coarsest unit
    /// from which every unit down has an integer `per`, every number is held in every granule, so the first start in
    /// each granule of that unit stands for the rest.
    private static func places(of granularity: Granularity) -> [BigInteger] {
        let grid = granularity.grid
        let level = granularity.unit.level
        guard case .chain = granularity.unit else {
            let repeating = grid.instant(grid.lengths[grid.repeatingLevel(through: level)][0])
            let length = Periodicity(count: 1, length: repeating).common(with: granularity).length
            var places: [BigInteger] = []
            var place = granularity.ceil(0)
            while let start = place, start < length {
                places.append(start)
                place = granularity.next(start)
            }
            
            return places
        }
        
        var fixed = level
        while fixed > 0, case .constant? = grid.calendar.units[fixed].per {
            fixed -= 1
        }
        var places: [BigInteger] = []
        let count = grid.descendants(of: grid.repeatingLevel(through: fixed), at: 0, to: fixed)
        var index: BigInteger = 0
        while index < count {
            let positions = grid.positions(ofIndex: index, level: fixed) + Array(repeating: 0, count: level - fixed)
            places.append(grid.instant(grid.start(of: positions)))
            index += 1
        }
        
        return places
    }
    
    /// Holds `node` as far after `placed` as `base` lies after `basePlaced`.
    private static func link(_ node: Int, from placed: Int, as base: Int, from basePlaced: Int) -> TimeAtom {
        .link(DifferenceLink(
            from: placed,
            to: node,
            baseFrom: basePlaced,
            baseTo: base,
            range: DistanceRange(least: Bound(0), most: Bound(0))
        ))
    }
    
    private static func all(_ atoms: [TimeAtom]) -> TimeFormula {
        .all(atoms.map { .atom($0) })
    }
}
