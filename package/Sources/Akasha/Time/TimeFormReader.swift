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
    
    /// The granule the span places after the one holding `anchor`, or for a range the granules from the one its
    /// `least` places to the one its `most` places, as an offset places them (AKASHA-8, Time in propositions).
    func window(placing range: SpanRange, after anchor: Anchor, for point: Int) -> PointWindow {
        do {
            return try offsetWindow(
                .after,
                anchor: anchor,
                offset: range,
                isOrdinal: false,
                part: nil,
                for: point
            )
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
    
    /// How long the span lasts, and a range at least as long as its `least` lasts and less than its `most` lasts
    /// (AKASHA-3, Spans).
    func lasting(_ range: SpanRange) throws(TimeOverflow) -> DistanceRange {
        DistanceRange(least: try lasting(range.least).least, most: try lasting(range.most).most)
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
    /// How long the span lasts: at least the sum over its keys of the number times the key's shortest granule, and
    /// less than the sum times the longest plus the longest granule of its unit (AKASHA-3, Spans).
    private func lasting(_ span: Span) throws(TimeOverflow) -> DistanceRange {
        let frame = try frame(span.calendar)
        let measure = try SpanMeasure(span, in: frame.grid, isOrdinal: false)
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
    
    /// The granule the span places after or before the one holding the anchor, or the window of the part list in it;
    /// for a range, the granules from the one its `least` places to the one its `most` places, or the window of the
    /// part list in one of them (AKASHA-8, Time forms).
    private func offsetWindow(
        _ direction: TimeDirection,
        anchor: Anchor,
        offset: SpanRange,
        isOrdinal: Bool,
        part: PartList?,
        for point: Int
    ) throws(TimeOverflow) -> PointWindow {
        let frame = try frame(offset.least.calendar)
        let measure = try SpanMeasure(offset.least, in: frame.grid, isOrdinal: isOrdinal)
        let granularity = Granularity(grid: frame.grid, unit: measure.unit)
        let held = try holding(node(of: anchor), in: granularity, origin: frame.origin)
        let target = try placed(after: held.start, measure, in: granularity, direction, origin: frame.origin)
        guard offset.isSingle else {
            let mostMeasure = try SpanMeasure(offset.most, in: frame.grid, isOrdinal: isOrdinal)
            let far = try placed(after: held.start, mostMeasure, in: granularity, direction, origin: frame.origin)
            let isAfter = direction == .after
            
            return try rangeWindow(
                from: isAfter ? target : far,
                to: isAfter ? far : target,
                definitions: held.atoms + target.atoms + far.atoms,
                in: granularity,
                part: part,
                origin: frame.origin,
                for: point
            )
        }
        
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
    
    /// The granules from `first` to `last`, both included, or the window of the part list in one of them (AKASHA-8,
    /// Time forms). The point lies in the window of a granule from `first` to `last` exactly where it lies in that of
    /// the granule holding it or, where a window runs into the next granule, of the one before, so its outside is
    /// known through those two. A part list of another calendar is placed in a granule between them that need not
    /// hold the point, so its outside is not known here.
    private func rangeWindow(
        from first: HeldGranule,
        to last: HeldGranule,
        definitions: [TimeAtom],
        in granularity: Granularity,
        part: PartList?,
        origin: Int,
        for point: Int
    ) throws(TimeOverflow) -> PointWindow {
        guard let part else {
            return PointWindow(
                definitions: definitions,
                lower: WindowEdge(node: first.start, offset: 0, isInclusive: true),
                upper: WindowEdge(node: last.end, offset: 0, isInclusive: false)
            )
        }
        
        let start = table.makeNode()
        let granule = try following(start, in: granularity, origin: origin)
        let between = granule.atoms + [
            .alignment(node: start, origin: origin, granularity),
            .difference(from: start, to: first.start, most: Bound(0)),
            .difference(from: last.start, to: start, most: Bound(0))
        ]
        if part.calendar != nil {
            let cross = try crossWindow(part, after: start, definitions: definitions, conditions: between)
            
            return PointWindow(
                definitions: cross.definitions,
                conditions: cross.conditions,
                lower: cross.lower,
                upper: cross.upper,
                isComplementable: false
            )
        }
        
        let grid = granularity.grid
        let window = try partWindow(part.parts, in: grid, unit: granularity.unit, length: nil)
        let from = try grid.instant(window.from)
        let to = try grid.instant(window.to)
        let held = try holding(point, in: granularity, origin: origin)
        let isRunningOn = window.isToFromEnd ? to > 0 : to > (try granularity.lengths().lowerBound)
        guard isRunningOn else {
            return PointWindow(
                definitions: definitions + held.atoms,
                conditions: [
                    .difference(from: held.start, to: first.start, most: Bound(0)),
                    .difference(from: last.start, to: held.start, most: Bound(0))
                ],
                exclusions: [
                    [.difference(from: first.start, to: held.start, most: Bound(0, isStrict: true))],
                    [.difference(from: held.start, to: last.start, most: Bound(0, isStrict: true))]
                ],
                lower: WindowEdge(node: held.start, offset: from, isInclusive: true),
                upper: WindowEdge(node: window.isToFromEnd ? held.end : held.start, offset: to, isInclusive: false)
            )
        }
        
        // The window of the granule before the one holding the point is the only other that may hold it.
        let previous = table.makeNode()
        let lengths = try granularity.lengths()
        let previousAtoms: [TimeAtom] = [
            .alignment(node: previous, origin: origin, granularity),
            .step(from: previous, to: held.start, origin: origin, .next(granularity)),
            .difference(from: previous, to: held.start, most: Bound(lengths.upperBound)),
            .difference(from: held.start, to: previous, most: Bound(try lengths.lowerBound.negated()))
        ]
        let lower = WindowEdge(node: start, offset: from, isInclusive: true)
        let upper = WindowEdge(node: window.isToFromEnd ? granule.end : start, offset: to, isInclusive: false)
        let heldStart = WindowEdge(node: held.start, offset: from, isInclusive: true)
        let heldBefore = try heldStart.outside(of: point, isLower: true)
        let previousEnd = WindowEdge(node: window.isToFromEnd ? held.start : previous, offset: to, isInclusive: false)
        let previousPast = try previousEnd.outside(of: point, isLower: false)
        let heldBeforeFirst = TimeAtom.difference(from: first.start, to: held.start, most: Bound(0, isStrict: true))
        let heldAfterLast = TimeAtom.difference(from: held.start, to: last.start, most: Bound(0, isStrict: true))
        let previousBeforeFirst = TimeAtom.difference(from: first.start, to: previous, most: Bound(0, isStrict: true))
        let previousAfterLast = TimeAtom.difference(from: previous, to: last.start, most: Bound(0, isStrict: true))
        
        return PointWindow(
            definitions: definitions + held.atoms + previousAtoms,
            conditions: between + [try lower.atom(of: point, isLower: true), try upper.atom(of: point, isLower: false)],
            exclusions: [
                [heldBeforeFirst],
                [previousAfterLast],
                [heldAfterLast, previousPast],
                [heldBefore, previousBeforeFirst],
                [heldBefore, previousPast]
            ],
            lower: nil,
            upper: nil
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
        let measure = try SpanMeasure(within, in: frame.grid, isOrdinal: false)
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
    
    private func gridUnit(of list: PartList, in grid: CalendarGrid) throws(TimeOverflow) -> GridUnit {
        guard let first = list.parts.first, let part = grid.calendar.part(named: first) else { throw TimeOverflow() }
        
        return try grid.unit(named: part.of)
    }
    
    /// The calendar `id` names, the reference calendar where `nil`.
    private func frame(_ id: String?) throws(TimeOverflow) -> CalendarFrame {
        guard let id = id ?? reference, let frame = frames[id] else { throw TimeOverflow() }
        
        return frame
    }
}
