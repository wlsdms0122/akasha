//
//  TimeFormReader.swift
//  Akasha
//

/// Reads times into the windows they allow a point (AKASHA-8, Time forms), counting dates, spans and part lists on
/// their calendars (AKASHA-3). Where a form leans on a granule that depends on a placement, such as the granule
/// holding an anchor or the one a span places after it, the granule's start and end are nodes of their own, held to
/// its calendar's starts.
struct TimeFormReader {
    // MARK: - Property
    private let table: PointTable
    /// The calendars whose granules lie in `Int`'s range, by id; a value of another admits no placement.
    private let frames: [String: CalendarFrame]
    private let reference: String?
    
    // MARK: - Initializer
    init(table: PointTable, frames: [String: CalendarFrame], reference: String?) {
        self.table = table
        self.frames = frames
        self.reference = reference
    }
    
    // MARK: - Public
    /// One window for each form of `time`, all of which hold.
    func windows(of time: Time, for point: Int) -> [PointWindow] {
        time.forms.map { form in
            do {
                return try window(of: form, for: point)
            } catch {
                return PointWindow(overflow: TimeOverflow())
            }
        }
    }
    
    /// The granule the span places after the one holding `anchor`, as an offset places it (AKASHA-8, Time in
    /// propositions).
    func window(placing span: Span, after anchor: Anchor, for point: Int) -> PointWindow {
        do {
            return try offsetWindow(.after, anchor: anchor, offset: span, isOrdinal: false, part: nil, for: point)
        } catch {
            return PointWindow(overflow: TimeOverflow())
        }
    }
    
    func node(of anchor: Anchor) -> Int {
        table.node(.event(anchor.event, anchor.point == .start ? .start : .end))
    }
    
    /// How ages are counted in the calendar (AKASHA-8, Time in propositions). `nil` where the granules of its first
    /// unit differ, or those of its `age`'s unit do, where ages are not counted here.
    func ageCount(in calendar: String?) throws(TimeOverflow) -> AgeCount? {
        let frame = try frame(calendar)
        let grid = frame.grid
        guard grid.isAlike(0) else { return nil }
        
        let length = try grid.instant(grid.length(0, at: 0))
        guard let age = grid.calendar.age else {
            return AgeCount(length: length, first: 0, granularity: nil, calendarOrigin: frame.origin)
        }
        guard let level = grid.calendar.unitIndex(named: age.unit), grid.isAlike(level) else { return nil }
        
        return AgeCount(
            length: length,
            first: age.first,
            granularity: Granularity(grid: grid, unit: .chain(level: level)),
            calendarOrigin: frame.origin
        )
    }
    
    /// The age in the first granule of an age counted in the calendar: its `age`'s `first`, and 0 without `age` or
    /// where the calendar admits no placement.
    func firstAge(in calendar: String?) -> Int {
        guard let frame = try? frame(calendar) else { return 0 }
        
        return frame.grid.calendar.age?.first ?? 0
    }
    
    /// The granule of `count`'s unit that holds `origin`, a stage's personal origin, whose start ages are counted from
    /// (`AgeCount`); `nil` where `count` has no unit and ages are counted from `origin` itself.
    func ageBase(of origin: Int, counted count: AgeCount) throws(TimeOverflow) -> HeldGranule? {
        guard let granularity = count.granularity else { return nil }
        
        return try holding(origin, in: granularity, origin: count.calendarOrigin)
    }
    
    /// How long the span lasts: at least the sum over its keys of the number times the key's shortest granule, and
    /// less than the sum times the longest plus the longest granule of its unit (AKASHA-3, Spans).
    func lasting(_ span: Span) throws(TimeOverflow) -> DistanceRange {
        let frame = try frame(span.calendar)
        let measure = try measure(span, in: frame.grid, isOrdinal: false)
        var least = 0
        var most = try Granularity(grid: frame.grid, unit: measure.unit).lengths().upperBound
        for member in span.object.members where member.name != "calendar" {
            guard
                case let .number(number) = member.value,
                let count = number.integer,
                let lengths = frame.grid.calendar.lengths(of: member.name)
            else {
                throw TimeOverflow()
            }
            
            least = try least.adding(try frame.grid.instant(try lengths.lowerBound.multiplied(by: count)))
            most = try most.adding(try frame.grid.instant(try lengths.upperBound.multiplied(by: count)))
        }
        
        return DistanceRange(least: Bound(least), most: Bound(most, isStrict: true))
    }
    
    /// The node a date's granule starts after and how far after it: a calendar's or an era's start is placed at the
    /// start of its date's granule (AKASHA-3, Other calendars).
    func start(of date: CalendarDate) throws(TimeOverflow) -> WindowEdge {
        let frame = try frame(date.calendar)
        let positions = try frame.grid.positions(of: date).compactMap { $0 }
        
        return WindowEdge(
            node: frame.origin,
            offset: try frame.grid.instant(try frame.grid.start(of: positions)),
            isInclusive: true
        )
    }
    
    // MARK: - Private
    private func window(of form: TimeForm, for point: Int) throws(TimeOverflow) -> PointWindow {
        switch form {
        case let .at(date, part):
            return try dateWindow(date, part: part, for: point)
            
        case let .offset(direction, anchor, offset, isOrdinal, part):
            return try offsetWindow(
                direction,
                anchor: anchor,
                offset: offset,
                isOrdinal: isOrdinal,
                part: part,
                for: point
            )
            
        case let .within(direction, anchor, within):
            return try withinWindow(direction, anchor: anchor, within: within, for: point)
            
        case let .part(list):
            return try partFormWindow(list, for: point)
        }
    }
    
    /// A date names a granule from the calendar's start, a date with an era from the first granule of the era, the
    /// granule of the first unit holding the era's start, and a partial date one in each granule of the unit above
    /// its first that holds its numbers (AKASHA-3, Instants and granules).
    private func dateWindow(_ date: CalendarDate, part: PartList?, for point: Int) throws(TimeOverflow) -> PointWindow {
        let calendar = date.calendar ?? reference
        let frame = try frame(calendar)
        let grid = frame.grid
        let positions = try grid.positions(of: date)
        guard let coarsest = positions.firstIndex(where: { $0 != nil }) else { throw TimeOverflow() }
        
        let known = positions.compactMap { $0 }
        let finest = coarsest + known.count - 1
        let length = grid.length(finest, at: known[known.count - 1])
        var window = PartWindow(from: 0, to: length, isToFromEnd: false)
        if let part, part.calendar == nil {
            window = try partWindow(part.parts, in: grid, unit: .chain(level: finest), length: length)
        }
        
        var definitions: [TimeAtom] = []
        var conditions: [TimeAtom] = []
        var exclusions: [[TimeAtom]] = []
        var isComplementable = true
        var base = frame.origin
        var offset = 0
        if coarsest == 0 {
            offset = try grid.start(of: known)
            if case let .string(era) = date.object["era"], let calendar {
                let eraStart = table.node(.calendar(calendar, era: era))
                let first = Granularity(grid: grid, unit: .chain(level: 0))
                let held = try holding(eraStart, in: first, origin: frame.origin)
                definitions = held.atoms
                base = held.start
            }
        } else {
            for level in coarsest...finest {
                offset = try offset.adding(try grid.offset(before: known[level - coarsest], level: level))
            }
            let parent = coarsest - 1
            let filter = grid.isAlike(parent) ? nil : GranuleFilter(leastChildren: known[0] + 1)
            let filtered = Granularity(grid: grid, unit: .chain(level: parent), filter: filter)
            if try offset.adding(window.to) > (grid.lengths[parent].min() ?? 0) {
                // The window runs past the parent's granule, so the parent does not hold the point.
                base = table.makeNode()
                conditions = [.alignment(node: base, origin: frame.origin, filtered)]
                isComplementable = false
            } else {
                let whole = Granularity(grid: grid, unit: .chain(level: parent))
                let held = try holding(point, in: whole, origin: frame.origin)
                definitions = held.atoms
                base = held.start
                if let filter {
                    let negated = Granularity(grid: grid, unit: .chain(level: parent), filter: filter.negated)
                    conditions = [.alignment(node: base, origin: frame.origin, filtered)]
                    exclusions = [[.alignment(node: base, origin: frame.origin, negated)]]
                }
            }
        }
        if let part, part.calendar != nil {
            let start = table.makeNode()
            let instant = try grid.instant(offset)
            definitions += [
                .difference(from: base, to: start, most: Bound(instant)),
                .difference(from: start, to: base, most: Bound(try instant.negated()))
            ]
            
            return try crossWindow(part, after: start, definitions: definitions, conditions: conditions)
        }
        
        return PointWindow(
            definitions: definitions,
            conditions: conditions,
            exclusions: exclusions,
            lower: WindowEdge(node: base, offset: try grid.instant(try offset.adding(window.from)), isInclusive: true),
            upper: WindowEdge(node: base, offset: try grid.instant(try offset.adding(window.to)), isInclusive: false),
            isComplementable: isComplementable
        )
    }
    
    /// The granule the span places after or before the one holding the anchor, or the window of the part list in it
    /// (AKASHA-8, Time forms).
    private func offsetWindow(
        _ direction: TimeDirection,
        anchor: Anchor,
        offset: Span,
        isOrdinal: Bool,
        part: PartList?,
        for point: Int
    ) throws(TimeOverflow) -> PointWindow {
        let frame = try frame(offset.calendar)
        let measure = try measure(offset, in: frame.grid, isOrdinal: isOrdinal)
        let granularity = Granularity(grid: frame.grid, unit: measure.unit)
        let held = try holding(node(of: anchor), in: granularity, origin: frame.origin)
        let target = try placed(after: held.start, measure, in: granularity, direction, origin: frame.origin)
        let definitions = held.atoms + target.atoms
        if let part, part.calendar != nil {
            return try crossWindow(part, after: target.start, definitions: definitions, conditions: [])
        }
        
        var window = PartWindow(from: 0, to: 0, isToFromEnd: true)
        if let part {
            window = try partWindow(part.parts, in: frame.grid, unit: measure.unit, length: nil)
        }
        let from = try frame.grid.instant(window.from)
        let to = try frame.grid.instant(window.to)
        
        return PointWindow(
            definitions: definitions,
            lower: WindowEdge(node: target.start, offset: from, isInclusive: true),
            upper: WindowEdge(node: window.isToFromEnd ? target.end : target.start, offset: to, isInclusive: false)
        )
    }
    
    /// The instants after the anchor's point, up to the end of the granule the span places after the one holding it,
    /// or those before the anchor's point, from the start of the one it places before; without a span, without end.
    /// The edge at the anchor is a strict bound (AKASHA-8, Time forms).
    private func withinWindow(
        _ direction: TimeDirection,
        anchor: Anchor,
        within: Span?,
        for point: Int
    ) throws(TimeOverflow) -> PointWindow {
        let anchorEdge = WindowEdge(node: node(of: anchor), offset: 0, isInclusive: false)
        guard let within else {
            return direction == .after
                ? PointWindow(lower: anchorEdge, upper: nil)
                : PointWindow(lower: nil, upper: anchorEdge)
        }
        
        let frame = try frame(within.calendar)
        let measure = try measure(within, in: frame.grid, isOrdinal: false)
        let granularity = Granularity(grid: frame.grid, unit: measure.unit)
        let held = try holding(anchorEdge.node, in: granularity, origin: frame.origin)
        let target = try placed(after: held.start, measure, in: granularity, direction, origin: frame.origin)
        let definitions = held.atoms + target.atoms
        
        return direction == .after
            ? PointWindow(
                definitions: definitions,
                lower: anchorEdge,
                upper: WindowEdge(node: target.end, offset: 0, isInclusive: false)
            )
            : PointWindow(
                definitions: definitions,
                lower: WindowEdge(node: target.start, offset: 0, isInclusive: true),
                upper: anchorEdge
            )
    }
    
    /// The window of the part list in any granule of its unit. One that runs into the next granule is placed from
    /// the granule it starts in, which then need not hold the point, so its outside is not known here.
    private func partFormWindow(_ list: PartList, for point: Int) throws(TimeOverflow) -> PointWindow {
        let frame = try frame(list.calendar)
        let unit = try gridUnit(of: list, in: frame.grid)
        let granularity = Granularity(grid: frame.grid, unit: unit)
        let window = try partWindow(list.parts, in: frame.grid, unit: unit, length: nil)
        let from = try frame.grid.instant(window.from)
        let to = try frame.grid.instant(window.to)
        let shortest = try granularity.lengths().lowerBound
        guard window.isToFromEnd || to > shortest else {
            let held = try holding(point, in: granularity, origin: frame.origin)
            
            return PointWindow(
                definitions: held.atoms,
                lower: WindowEdge(node: held.start, offset: from, isInclusive: true),
                upper: WindowEdge(node: held.start, offset: to, isInclusive: false)
            )
        }
        
        let start = table.makeNode()
        let granule = try following(start, in: granularity, origin: frame.origin)
        
        return PointWindow(
            conditions: [.alignment(node: start, origin: frame.origin, granularity)] + granule.atoms,
            lower: WindowEdge(node: start, offset: from, isInclusive: true),
            upper: WindowEdge(node: window.isToFromEnd ? granule.end : start, offset: to, isInclusive: false),
            isComplementable: false
        )
    }
    
    /// The first window of a part list of another calendar that starts at or after `formStart`, the start of the
    /// form's granule (AKASHA-8, Time forms).
    private func crossWindow(
        _ list: PartList,
        after formStart: Int,
        definitions: [TimeAtom],
        conditions: [TimeAtom]
    ) throws(TimeOverflow) -> PointWindow {
        let frame = try frame(list.calendar)
        let unit = try gridUnit(of: list, in: frame.grid)
        let granularity = Granularity(grid: frame.grid, unit: unit)
        let window = try partWindow(list.parts, in: frame.grid, unit: unit, length: nil)
        let from = try frame.grid.instant(window.from)
        let earlier = table.makeNode()
        let previous = try following(earlier, in: granularity, origin: frame.origin)
        let granule = try following(previous.end, in: granularity, origin: frame.origin)
        let atoms = previous.atoms + granule.atoms + [
            .alignment(node: earlier, origin: frame.origin, granularity),
            .difference(from: formStart, to: earlier, most: Bound(try from.negated(), isStrict: true)),
            .difference(from: previous.end, to: formStart, most: Bound(from))
        ]
        
        return PointWindow(
            definitions: definitions + atoms,
            conditions: conditions,
            lower: WindowEdge(node: previous.end, offset: from, isInclusive: true),
            upper: WindowEdge(
                node: window.isToFromEnd ? granule.end : previous.end,
                offset: try frame.grid.instant(window.to),
                isInclusive: false
            )
        )
    }
    
    /// The granule of `granularity` holding `point`.
    private func holding(_ point: Int, in granularity: Granularity, origin: Int) throws(TimeOverflow) -> HeldGranule {
        let start = table.makeNode()
        let granule = try following(start, in: granularity, origin: origin)
        let atoms = granule.atoms + [
            .alignment(node: start, origin: origin, granularity),
            .difference(from: point, to: start, most: Bound(0)),
            .difference(from: granule.end, to: point, most: Bound(0, isStrict: true))
        ]
        
        return HeldGranule(start: start, end: granule.end, atoms: atoms)
    }
    
    /// The granule starting at `start`, which is a start of `granularity`: a new node for its end, the next start.
    private func following(_ start: Int, in granularity: Granularity, origin: Int) throws(TimeOverflow) -> HeldGranule {
        let end = table.makeNode()
        let lengths = try granularity.lengths()
        let atoms: [TimeAtom] = [
            .alignment(node: end, origin: origin, granularity),
            .step(from: start, to: end, origin: origin, .next(granularity)),
            .difference(from: start, to: end, most: Bound(lengths.upperBound)),
            .difference(from: end, to: start, most: Bound(try lengths.lowerBound.negated()))
        ]
        
        return HeldGranule(start: start, end: end, atoms: atoms)
    }
    
    /// The granule the span places after or before the one starting at `start`. Its distance from `start` is bound
    /// as well, so that the network sees it where the granules are not placed: exactly where every unit down from a
    /// key holds its count in every granule and the key's granules have one length, and otherwise between the counts
    /// of the key's granules one fewer and one more than its number, each of the shortest and the longest.
    private func placed(
        after start: Int,
        _ measure: SpanMeasure,
        in granularity: Granularity,
        _ direction: TimeDirection,
        origin: Int
    ) throws(TimeOverflow) -> HeldGranule {
        let grid = granularity.grid
        var least = 0
        var most = 0
        for key in measure.keys {
            let lengths = grid.lengths[key.level]
            let isPreserved = stride(from: key.level + 1, through: measure.unit.level, by: 1).allSatisfy { level in
                if case .constant = grid.calendar.units[level].per {
                    return true
                }
                
                return false
            }
            let shortest = try grid.instant(lengths.min() ?? 1)
            let longest = try grid.instant(lengths.max() ?? 1)
            if key.level == measure.unit.level || isPreserved && grid.isAlike(key.level) {
                least = try least.adding(try shortest.multiplied(by: key.count))
                most = try most.adding(try longest.multiplied(by: key.count))
            } else {
                least = try least.adding(try shortest.multiplied(by: max(key.count - 1, 0)))
                most = try most.adding(try longest.multiplied(by: try key.count.adding(1)))
            }
        }
        
        let target = table.makeNode()
        let granule = try following(target, in: granularity, origin: origin)
        let step = GranuleStep.placement(granularity, keys: measure.keys, direction: direction)
        let isAfter = direction == .after
        let atoms = granule.atoms + [
            .alignment(node: target, origin: origin, granularity),
            .step(from: start, to: target, origin: origin, step),
            .difference(from: start, to: target, most: Bound(isAfter ? most : try least.negated())),
            .difference(from: target, to: start, most: Bound(isAfter ? try least.negated() : most))
        ]
        
        return HeldGranule(start: target, end: granule.end, atoms: atoms)
    }
    
    /// The window of a part list in a granule of `unit`, `length` long where known: each part but the last narrows
    /// to one granule of its sub-unit, and the last runs from the start of its `from` to the end of its `to`, in the
    /// next granule where `to` is less than `from` (AKASHA-3, Instants and granules). A part of a cycle whose unit's
    /// granules differ in length has no fixed place in the cycle's granule, so it is taken as the whole granule.
    private func partWindow(
        _ names: [String],
        in grid: CalendarGrid,
        unit: GridUnit,
        length: Int?
    ) throws(TimeOverflow) -> PartWindow {
        var start = 0
        var level = unit.level
        var isCycle = unit != .chain(level: unit.level)
        var length = length
        if length == nil, grid.isAlike(level) {
            length = try grid.lengths[level][0].multiplied(by: unit.stride)
        }
        for (index, name) in names.enumerated() {
            guard let part = grid.calendar.part(named: name) else { throw TimeOverflow() }
            
            let subLevel = isCycle ? level : level + 1
            let base = isCycle ? 1 : grid.calendar.units[subLevel].first
            if isCycle, !grid.isAlike(subLevel) {
                return PartWindow(from: 0, to: 0, isToFromEnd: true)
            }
            
            let from = try grid.offset(before: part.from - base, level: subLevel)
            guard index == names.count - 1 else {
                start = try start.adding(from)
                length = grid.length(subLevel, at: part.from - base)
                level = subLevel
                isCycle = false
                continue
            }
            
            let to = try grid.offset(before: part.to - base + 1, level: subLevel)
            guard part.to < part.from else {
                return PartWindow(from: try start.adding(from), to: try start.adding(to), isToFromEnd: false)
            }
            guard let length else { return PartWindow(from: from, to: to, isToFromEnd: true) }
            
            return PartWindow(from: try start.adding(from), to: try start.adding(length).adding(to), isToFromEnd: false)
        }
        
        throw TimeOverflow()
    }
    
    /// The span's unit and keys, its finest number one less where `isOrdinal` (AKASHA-8, Time forms).
    private func measure(_ span: Span, in grid: CalendarGrid, isOrdinal: Bool) throws(TimeOverflow) -> SpanMeasure {
        var chainKeys: [SpanKey] = []
        var cycle: (unit: GridUnit, count: Int)?
        for member in span.object.members where member.name != "calendar" {
            guard case let .number(number) = member.value, let count = number.integer else { throw TimeOverflow() }
            
            let unit = try gridUnit(named: member.name, in: grid)
            if case .cycle = unit {
                cycle = (unit, count)
            } else {
                chainKeys.append(SpanKey(level: unit.level, count: count))
            }
        }
        chainKeys.sort { $0.level < $1.level }
        if isOrdinal, let finest = chainKeys.last {
            chainKeys[chainKeys.count - 1] = SpanKey(level: finest.level, count: finest.count - 1)
        } else if isOrdinal, let current = cycle {
            cycle = (current.unit, current.count - 1)
        }
        guard let cycle else {
            guard let finest = chainKeys.last else { throw TimeOverflow() }
            
            return SpanMeasure(unit: .chain(level: finest.level), keys: chainKeys)
        }
        
        let cycleKey = SpanKey(level: cycle.unit.level, count: try cycle.count.multiplied(by: cycle.unit.stride))
        let unit = chainKeys.last.map { GridUnit.chain(level: $0.level) } ?? cycle.unit
        
        return SpanMeasure(unit: unit, keys: [cycleKey] + chainKeys)
    }
    
    private func gridUnit(of list: PartList, in grid: CalendarGrid) throws(TimeOverflow) -> GridUnit {
        guard let first = list.parts.first, let part = grid.calendar.part(named: first) else { throw TimeOverflow() }
        
        return try gridUnit(named: part.of, in: grid)
    }
    
    /// A chain unit by its level, or a cycle with the index of the granule of its unit its `start` names.
    private func gridUnit(named name: String, in grid: CalendarGrid) throws(TimeOverflow) -> GridUnit {
        if let level = grid.calendar.unitIndex(named: name) {
            return .chain(level: level)
        }
        guard
            let cycle = grid.calendar.cycle(named: name),
            let level = grid.calendar.unitIndex(named: cycle.unit)
        else {
            throw TimeOverflow()
        }
        
        let start = try grid.index(of: try grid.positions(of: cycle.start).compactMap { $0 })
        
        return .cycle(level: level, per: cycle.per, startIndex: start)
    }
    
    /// The calendar `id` names, the reference calendar where `nil`.
    private func frame(_ id: String?) throws(TimeOverflow) -> CalendarFrame {
        guard let id = id ?? reference, let frame = frames[id] else { throw TimeOverflow() }
        
        return frame
    }
}
