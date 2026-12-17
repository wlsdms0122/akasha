//
//  TimeFormReader.swift
//  Akasha
//

/// Reads times into the windows they allow a point, counting dates, spans and part lists on their calendars. Where a
/// form leans on a granule that depends on a placement, such as the granule holding an anchor or the one a span places
/// after it, the granule's start and end are nodes of their own, held to its calendar's starts.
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
    /// `least` places to the one its `most` places, as an offset places them.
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
    
    /// How ages are counted in the calendar. `nil` where the granules of its first unit differ, or those of its `age`'s
    /// unit do, where ages are not counted here.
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
    
    /// How long the span lasts, and a range at least as long as its `least` lasts and less than its `most` lasts.
    func lasting(_ range: SpanRange) throws(TimeOverflow) -> DistanceRange {
        DistanceRange(least: try lasting(range.least).least, most: try lasting(range.most).most)
    }
    
    /// The node a date's granule starts after and how far after it: a calendar's or an era's start is placed at the
    /// start of its date's granule.
    func start(of date: CalendarDate) throws(TimeOverflow) -> WindowEdge {
        let frame = try frame(date.calendar)
        let positions = try frame.grid.positions(of: date).compactMap { $0 }
        
        return WindowEdge(
            node: frame.origin,
            offset: try frame.grid.instant(try frame.grid.start(of: positions)),
            isInclusive: true
        )
    }
    
    /// The granule `form` names of `span`'s calendar, of the span's unit or a unit after it: that of an `at` form's
    /// full date, with or without an era, or of an offset form. `nil` where the form names none such, as a bound form,
    /// a part form and a partial date do.
    func granule(of form: TimeForm, atOrAfterUnitOf span: Span) throws(TimeOverflow) -> FormGranule? {
        guard let calendar = span.calendar ?? reference else { throw TimeOverflow() }
        
        let unit = try SpanMeasure(span, in: try frame(calendar).grid, isOrdinal: false).unit
        switch form {
        case let .at(date, part):
            guard (date.calendar ?? reference) == calendar else { return nil }
            
            return try dateGranule(date, part: part, calendar: calendar, atOrAfter: unit)
            
        case let .offset(direction, anchor, offset, isOrdinal, part):
            guard (offset.least.calendar ?? reference) == calendar else { return nil }
            
            return try offsetGranule(
                direction,
                anchor: anchor,
                offset: offset,
                isOrdinal: isOrdinal,
                part: part,
                calendar: calendar,
                atOrAfter: unit
            )
            
        case .bound, .part:
            return nil
        }
    }
    
    /// The granule of `span`'s unit on its calendar that holds `point`.
    func granule(holding point: Int, inUnitOf span: Span) throws(TimeOverflow) -> FormGranule {
        guard let calendar = span.calendar ?? reference else { throw TimeOverflow() }
        
        let frame = try frame(calendar)
        let unit = try SpanMeasure(span, in: frame.grid, isOrdinal: false).unit
        let held = try holding(point, in: Granularity(grid: frame.grid, unit: unit), origin: frame.origin)
        
        return FormGranule(
            start: held.start,
            calendar: calendar,
            frame: frame,
            unit: unit,
            part: nil,
            definitions: held.atoms
        )
    }
    
    /// The window `granule`'s form gives in the granule of its unit that starts at `start`, a start of that unit: the
    /// whole granule, or the window of its part list taken in it as the form takes it in its own granule.
    func window(of granule: FormGranule, at start: Int) throws(TimeOverflow) -> PointWindow {
        if let part = granule.part, part.calendar != nil {
            return try crossWindow(part, after: start, definitions: [], conditions: [])
        }
        
        let granularity = granule.granularity
        let held = try following(start, in: granularity, origin: granule.frame.origin)
        
        return try window(in: held, of: granularity, part: granule.part, definitions: held.atoms)
    }
    
    /// The window `granule`'s form gives in the granules of its unit from the one starting at `first` to the one
    /// starting at `last`, both included, each a start of that unit: those granules, or the window of its part list
    /// in any of them. It is empty where `first` is after `last`.
    func window(
        of granule: FormGranule,
        from first: Int,
        to last: Int,
        for point: Int
    ) throws(TimeOverflow) -> PointWindow {
        guard first != last else { return try window(of: granule, at: first) }
        
        let granularity = granule.granularity
        let origin = granule.frame.origin
        let near = try following(first, in: granularity, origin: origin)
        let far = try following(last, in: granularity, origin: origin)
        
        return try rangeWindow(
            from: near,
            to: far,
            definitions: near.atoms + far.atoms,
            in: granularity,
            part: granule.part,
            origin: origin,
            for: point
        )
    }
    
    /// The granularities `granule`'s part list reads, one for each part's unit, on the part list's calendar or else on
    /// the granule's; empty without a part list.
    func granularities(of granule: FormGranule) throws(TimeOverflow) -> [Granularity] {
        guard let list = granule.part else { return [] }
        
        let grid = list.calendar == nil ? granule.frame.grid : try frame(list.calendar).grid
        var granularities: [Granularity] = []
        for name in list.parts {
            guard let part = grid.calendar.part(named: name) else { throw TimeOverflow() }
            
            granularities.append(Granularity(grid: grid, unit: try grid.unit(named: part.of)))
        }
        
        return granularities
    }
    
    /// The granule of `granule`'s unit that `measure`, a span of its calendar, places after or before it, with its
    /// numbers within its parents from the span's unit down to its own.
    func granule(
        placing measure: SpanMeasure,
        _ direction: TimeDirection,
        from granule: FormGranule
    ) throws(TimeOverflow) -> HeldGranule {
        try placed(after: granule.start, measure, in: granule.granularity, direction, origin: granule.frame.origin)
    }
    
    // MARK: - Private
    /// How long the span lasts: at least the sum over its keys of the number times the key's shortest granule, and
    /// less than the sum times the longest plus the longest granule of its unit.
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
            
        case let .bound(direction, anchor):
            // The anchor's point is a strict bound, and the other side has none.
            let edge = WindowEdge(node: node(of: anchor), offset: 0, isInclusive: false)
            
            return direction == .after ? PointWindow(lower: edge, upper: nil) : PointWindow(lower: nil, upper: edge)
            
        case let .part(list):
            return try partFormWindow(list, for: point)
        }
    }
    
    /// A date names a granule from the calendar's start, a date with an era from the first granule of the era, the
    /// granule of the first unit holding the era's start, and a partial date one in each granule of the unit above
    /// its first that holds its numbers. A partial date's window may run past that granule, where the point lies in it
    /// exactly where it lies in that of the granule holding it or of one of the few before.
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
        guard coarsest > 0 else {
            var base = frame.origin
            var definitions: [TimeAtom] = []
            if let held = try eraGranule(of: date, calendar: calendar, in: frame) {
                definitions = held.atoms
                base = held.start
            }
            
            return try dateWindow(
                window,
                part: part,
                after: base,
                offset: try grid.start(of: known),
                in: grid,
                definitions: definitions
            )
        }
        
        var offset = 0
        for level in coarsest...finest {
            offset = try offset.adding(try grid.offset(before: known[level - coarsest], level: level))
        }
        let parent = coarsest - 1
        let whole = Granularity(grid: grid, unit: .chain(level: parent))
        let filter = grid.isAlike(parent) ? nil : GranuleFilter(leastChildren: known[0] + 1)
        let filtered = Granularity(grid: grid, unit: .chain(level: parent), filter: filter)
        var reach = try grid.instant(window.to)
        if let part, part.calendar != nil {
            reach = try crossReach(part)
        }
        // A parent with the date's child is at least `offset` and the child's length long, so the window of the j-th
        // parent before the one holding the point reaches it only where j - 1 shortest parents fall short of `excess`.
        let shortest = try whole.lengths().lowerBound
        let excess = try reach.subtracting(try grid.instant(length))
        let count = min(
            granuleCount(reaching: try grid.instant(offset).adding(reach), shortest: shortest),
            excess > 0 ? granuleCount(reaching: excess, shortest: shortest) + 1 : 1
        )
        // The window in a parent granule, where that granule has the date's child.
        let inParent = { (granule: HeldGranule, definitions: [TimeAtom]) throws(TimeOverflow) -> PointWindow in
            guard let filter else {
                return try self.dateWindow(
                    window,
                    part: part,
                    after: granule.start,
                    offset: offset,
                    in: grid,
                    definitions: definitions
                )
            }
            
            let negated = Granularity(grid: grid, unit: .chain(level: parent), filter: filter.negated)
            
            return try self.dateWindow(
                window,
                part: part,
                after: granule.start,
                offset: offset,
                in: grid,
                definitions: definitions,
                conditions: [.alignment(node: granule.start, origin: frame.origin, filtered)],
                exclusions: [[.alignment(node: granule.start, origin: frame.origin, negated)]]
            )
        }
        // The admitted parents are those of `filtered`, so a window in one is admitted.
        let union = windowUnion(definitions: [], count: count, in: filtered, origin: frame.origin, range: nil) {
            start throws(TimeOverflow) in
            try self.dateWindow(window, part: part, after: start, offset: offset, in: grid, definitions: [])
        }
        guard count > 1 else {
            let held = try holding(point, in: whole, origin: frame.origin)
            
            return try inParent(held, held.atoms).described(by: union)
        }
        
        return try unionWindow(
            definitions: [],
            count: count,
            in: whole,
            origin: frame.origin,
            for: point,
            union: union
        ) { candidate throws(TimeOverflow) in
            try inParent(candidate, [])
        }
    }
    
    /// The window of a date's granule, `offset` after `base`, or of its part list in it: `window` for a part list of
    /// the date's calendar, the first window starting at or after the granule's start for one of another.
    private func dateWindow(
        _ window: PartWindow,
        part: PartList?,
        after base: Int,
        offset: Int,
        in grid: CalendarGrid,
        definitions: [TimeAtom],
        conditions: [TimeAtom] = [],
        exclusions: [[TimeAtom]] = []
    ) throws(TimeOverflow) -> PointWindow {
        if let part, part.calendar != nil {
            let start = table.makeNode()
            
            return try crossWindow(
                part,
                after: start,
                definitions: definitions + (try pin(start, try grid.instant(offset), after: base)),
                conditions: conditions,
                exclusions: exclusions
            )
        }
        
        return PointWindow(
            definitions: definitions,
            conditions: conditions,
            exclusions: exclusions,
            lower: WindowEdge(node: base, offset: try grid.instant(try offset.adding(window.from)), isInclusive: true),
            upper: WindowEdge(node: base, offset: try grid.instant(try offset.adding(window.to)), isInclusive: false)
        )
    }
    
    /// The granule the span places after or before the one holding the anchor, or the window of the part list in it;
    /// for a range, the granules from the one its `least` places to the one its `most` places, or the window of the
    /// part list in one of them.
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
        let placed = try granules(
            placing: offset,
            direction,
            after: anchor,
            isOrdinal: isOrdinal,
            in: granularity,
            origin: frame.origin
        )
        guard offset.isSingle else {
            return try rangeWindow(
                from: placed.first,
                to: placed.last,
                definitions: placed.definitions,
                in: granularity,
                part: part,
                origin: frame.origin,
                for: point
            )
        }
        
        return try window(in: placed.first, of: granularity, part: part, definitions: placed.definitions)
    }
    
    /// The granules the offset places after or before the one holding the anchor, in the order of time: from the one
    /// its `least` places to the one its `most` places, one granule for a single span, and the atoms that place them.
    private func granules(
        placing offset: SpanRange,
        _ direction: TimeDirection,
        after anchor: Anchor,
        isOrdinal: Bool,
        in granularity: Granularity,
        origin: Int
    ) throws(TimeOverflow) -> (first: HeldGranule, last: HeldGranule, definitions: [TimeAtom]) {
        let measure = try SpanMeasure(offset.least, in: granularity.grid, isOrdinal: isOrdinal)
        let held = try holding(node(of: anchor), in: granularity, origin: origin)
        let target = try placed(after: held.start, measure, in: granularity, direction, origin: origin)
        guard !offset.isSingle else { return (target, target, held.atoms + target.atoms) }
        
        let mostMeasure = try SpanMeasure(offset.most, in: granularity.grid, isOrdinal: isOrdinal)
        let far = try placed(after: held.start, mostMeasure, in: granularity, direction, origin: origin)
        let isAfter = direction == .after
        
        return (isAfter ? target : far, isAfter ? far : target, held.atoms + target.atoms + far.atoms)
    }
    
    /// The window of the part list in `granule`, one of `granularity`, or the whole granule without one; for a part
    /// list of another calendar, the first of its windows that starts at or after the granule's start.
    private func window(
        in granule: HeldGranule,
        of granularity: Granularity,
        part: PartList?,
        definitions: [TimeAtom]
    ) throws(TimeOverflow) -> PointWindow {
        if let part, part.calendar != nil {
            return try crossWindow(part, after: granule.start, definitions: definitions, conditions: [])
        }
        
        let grid = granularity.grid
        var window = PartWindow(from: 0, to: 0, isToFromEnd: true)
        if let part {
            window = try partWindow(part.parts, in: grid, unit: granularity.unit, length: nil)
        }
        let from = try grid.instant(window.from)
        let to = try grid.instant(window.to)
        
        return PointWindow(
            definitions: definitions,
            lower: WindowEdge(node: granule.start, offset: from, isInclusive: true),
            upper: WindowEdge(node: window.isToFromEnd ? granule.end : granule.start, offset: to, isInclusive: false)
        )
    }
    
    /// The granules from `first` to `last`, both included, or the window of the part list in one of them. The point
    /// lies in the window of a granule from `first` to `last` exactly where it lies in that of the granule holding it
    /// or, where a window runs into the next granule, of the one before; for a part list of another calendar, of the
    /// granule holding it or of one of those before it that `crossReach` can reach from.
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
        let between = granule.atoms + atoms(placing: start, from: first, to: last, in: granularity, origin: origin)
        let range = (first: first.start, last: last.start)
        if part.calendar != nil {
            let count = granuleCount(reaching: try crossReach(part), shortest: try granularity.lengths().lowerBound)
            let union = windowUnion(
                definitions: definitions,
                count: count,
                in: granularity,
                origin: origin,
                range: range
            ) { start throws(TimeOverflow) in
                try self.crossWindow(part, after: start, definitions: [], conditions: [])
            }
            
            return try unionWindow(
                definitions: definitions,
                count: count,
                in: granularity,
                origin: origin,
                for: point,
                union: union
            ) { candidate throws(TimeOverflow) in
                try crossWindow(
                    part,
                    after: candidate.start,
                    definitions: [],
                    conditions: [
                        .difference(from: candidate.start, to: first.start, most: Bound(0)),
                        .difference(from: last.start, to: candidate.start, most: Bound(0))
                    ],
                    exclusions: [
                        [.difference(from: first.start, to: candidate.start, most: Bound(0, isStrict: true))],
                        [.difference(from: candidate.start, to: last.start, most: Bound(0, isStrict: true))]
                    ]
                )
            }
        }
        
        let grid = granularity.grid
        let window = try partWindow(part.parts, in: grid, unit: granularity.unit, length: nil)
        let from = try grid.instant(window.from)
        let to = try grid.instant(window.to)
        let held = try holding(point, in: granularity, origin: origin)
        let isRunningOn = window.isToFromEnd ? to > 0 : to > (try granularity.lengths().lowerBound)
        let union = windowUnion(
            definitions: definitions,
            count: isRunningOn ? 2 : 1,
            in: granularity,
            origin: origin,
            range: range
        ) { start throws(TimeOverflow) in
            try self.window(
                from: from,
                to: to,
                isToFromEnd: window.isToFromEnd,
                at: start,
                in: granularity,
                origin: origin
            )
        }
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
                upper: WindowEdge(node: window.isToFromEnd ? held.end : held.start, offset: to, isInclusive: false),
                union: union
            )
        }
        
        // The window of the granule before the one holding the point is the only other that may hold it.
        let before = try preceding(held, in: granularity, origin: origin)
        let previous = before.start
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
            definitions: definitions + held.atoms + before.atoms,
            conditions: between + [try lower.atom(of: point, isLower: true), try upper.atom(of: point, isLower: false)],
            exclusions: [
                [heldBeforeFirst],
                [previousAfterLast],
                [heldAfterLast, previousPast],
                [heldBefore, previousBeforeFirst],
                [heldBefore, previousPast]
            ],
            lower: nil,
            upper: nil,
            union: union
        )
    }
    
    /// The window of the part list in any granule of its unit. One that runs into the next granule is placed from
    /// the granule it starts in, so the point lies in it exactly where it lies in that of the granule holding it or of
    /// the one before.
    private func partFormWindow(_ list: PartList, for point: Int) throws(TimeOverflow) -> PointWindow {
        let frame = try frame(list.calendar)
        let unit = try gridUnit(of: list, in: frame.grid)
        let granularity = Granularity(grid: frame.grid, unit: unit)
        let window = try partWindow(list.parts, in: frame.grid, unit: unit, length: nil)
        let from = try frame.grid.instant(window.from)
        let to = try frame.grid.instant(window.to)
        let shortest = try granularity.lengths().lowerBound
        let isRunningOn = window.isToFromEnd || to > shortest
        let union = windowUnion(
            definitions: [],
            count: isRunningOn ? 2 : 1,
            in: granularity,
            origin: frame.origin,
            range: nil
        ) { start throws(TimeOverflow) in
            try self.window(
                from: from,
                to: to,
                isToFromEnd: window.isToFromEnd,
                at: start,
                in: granularity,
                origin: frame.origin
            )
        }
        guard isRunningOn else {
            let held = try holding(point, in: granularity, origin: frame.origin)
            
            return PointWindow(
                definitions: held.atoms,
                lower: WindowEdge(node: held.start, offset: from, isInclusive: true),
                upper: WindowEdge(node: held.start, offset: to, isInclusive: false),
                union: union
            )
        }
        
        // The window in `granule`, one of the part's unit.
        let inGranule = { (granule: HeldGranule) in
            let end = window.isToFromEnd ? granule.end : granule.start
            
            return PointWindow(
                lower: WindowEdge(node: granule.start, offset: from, isInclusive: true),
                upper: WindowEdge(node: end, offset: to, isInclusive: false)
            )
        }
        
        return try unionWindow(
            definitions: [],
            count: 2,
            in: granularity,
            origin: frame.origin,
            for: point,
            union: union
        ) { candidate throws(TimeOverflow) in
            inGranule(candidate)
        }
    }
    
    /// The window of a part from `from` to `to` in the granule of `granularity` starting at `start`, both counted from
    /// that granule's start, or `to` from its end where `isToFromEnd`.
    private func window(
        from: Int,
        to: Int,
        isToFromEnd: Bool,
        at start: Int,
        in granularity: Granularity,
        origin: Int
    ) throws(TimeOverflow) -> PointWindow {
        guard isToFromEnd else {
            return PointWindow(
                lower: WindowEdge(node: start, offset: from, isInclusive: true),
                upper: WindowEdge(node: start, offset: to, isInclusive: false)
            )
        }
        
        let granule = try following(start, in: granularity, origin: origin)
        
        return PointWindow(
            definitions: granule.atoms,
            lower: WindowEdge(node: start, offset: from, isInclusive: true),
            upper: WindowEdge(node: granule.end, offset: to, isInclusive: false)
        )
    }
    
    /// The first window of a part list of another calendar that starts at or after `formStart`, the start of the
    /// form's granule, with the form's own `definitions`, `conditions` and `exclusions`.
    private func crossWindow(
        _ list: PartList,
        after formStart: Int,
        definitions: [TimeAtom],
        conditions: [TimeAtom],
        exclusions: [[TimeAtom]] = []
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
            exclusions: exclusions,
            lower: WindowEdge(node: previous.end, offset: from, isInclusive: true),
            upper: WindowEdge(
                node: window.isToFromEnd ? granule.end : previous.end,
                offset: try frame.grid.instant(window.to),
                isInclusive: false
            )
        )
    }
    
    /// A bound on how far past `formStart` the window `crossWindow` places ends, in reference granules: the granule
    /// of the list's unit it is taken in starts less than the longest such granule, less the window's `from`, after
    /// `formStart`.
    private func crossReach(_ list: PartList) throws(TimeOverflow) -> Int {
        let frame = try frame(list.calendar)
        let unit = try gridUnit(of: list, in: frame.grid)
        let window = try partWindow(list.parts, in: frame.grid, unit: unit, length: nil)
        let longest = try Granularity(grid: frame.grid, unit: unit).lengths().upperBound
        let end = try frame.grid.instant(window.to).adding(window.isToFromEnd ? longest : 0)
        
        return try longest.subtracting(try frame.grid.instant(window.from)).adding(end)
    }
    
    /// The granule a full date names, as a node pinned to its start; `nil` for a partial date or a date of a unit
    /// before `unit`.
    private func dateGranule(
        _ date: CalendarDate,
        part: PartList?,
        calendar: String,
        atOrAfter unit: GridUnit
    ) throws(TimeOverflow) -> FormGranule? {
        let frame = try frame(calendar)
        let positions = try frame.grid.positions(of: date)
        guard positions.firstIndex(where: { $0 != nil }) == 0 else { return nil }
        
        let known = positions.compactMap { $0 }
        let dateUnit = GridUnit.chain(level: known.count - 1)
        guard dateUnit.isAtOrAfter(unit) else { return nil }
        
        var base = frame.origin
        var definitions: [TimeAtom] = []
        if let held = try eraGranule(of: date, calendar: calendar, in: frame) {
            definitions = held.atoms
            base = held.start
        }
        let start = table.makeNode()
        definitions += try pin(start, try frame.grid.instant(try frame.grid.start(of: known)), after: base)
        
        return FormGranule(
            start: start,
            calendar: calendar,
            frame: frame,
            unit: dateUnit,
            part: part,
            definitions: definitions
        )
    }
    
    /// The granule an offset form's span places, or for a range a node held to any one of the granules it places;
    /// `nil` where its unit is before `unit`.
    private func offsetGranule(
        _ direction: TimeDirection,
        anchor: Anchor,
        offset: SpanRange,
        isOrdinal: Bool,
        part: PartList?,
        calendar: String,
        atOrAfter unit: GridUnit
    ) throws(TimeOverflow) -> FormGranule? {
        let frame = try frame(calendar)
        let measure = try SpanMeasure(offset.least, in: frame.grid, isOrdinal: isOrdinal)
        guard measure.unit.isAtOrAfter(unit) else { return nil }
        
        let granularity = Granularity(grid: frame.grid, unit: measure.unit)
        let placed = try granules(
            placing: offset,
            direction,
            after: anchor,
            isOrdinal: isOrdinal,
            in: granularity,
            origin: frame.origin
        )
        var start = placed.first.start
        var conditions: [TimeAtom] = []
        if !offset.isSingle {
            start = table.makeNode()
            conditions = atoms(
                placing: start,
                from: placed.first,
                to: placed.last,
                in: granularity,
                origin: frame.origin
            )
        }
        
        return FormGranule(
            start: start,
            calendar: calendar,
            frame: frame,
            unit: measure.unit,
            part: part,
            definitions: placed.definitions,
            conditions: conditions
        )
    }
    
    /// The granule of the first unit holding the start of the date's era, which its first unit counts from; `nil` for
    /// a date without an era.
    private func eraGranule(
        of date: CalendarDate,
        calendar: String?,
        in frame: CalendarFrame
    ) throws(TimeOverflow) -> HeldGranule? {
        guard case let .string(era) = date.object["era"], let calendar else { return nil }
        
        let eraStart = table.node(.calendar(calendar, era: era))
        let first = Granularity(grid: frame.grid, unit: .chain(level: 0))
        
        return try holding(eraStart, in: first, origin: frame.origin)
    }
    
    /// Holds `node` to `instant` after `base`.
    private func pin(_ node: Int, _ instant: Int, after base: Int) throws(TimeOverflow) -> [TimeAtom] {
        [
            .difference(from: base, to: node, most: Bound(instant)),
            .difference(from: node, to: base, most: Bound(try instant.negated()))
        ]
    }
    
    /// Holds `start` to a start of `granularity` from `first`'s to `last`'s, both included.
    private func atoms(
        placing start: Int,
        from first: HeldGranule,
        to last: HeldGranule,
        in granularity: Granularity,
        origin: Int
    ) -> [TimeAtom] {
        [
            .alignment(node: start, origin: origin, granularity),
            .difference(from: start, to: first.start, most: Bound(0)),
            .difference(from: last.start, to: start, most: Bound(0))
        ]
    }
    
    /// The window of the union of the windows `member` gives in the granules of `granularity`, where only those of
    /// the granule holding `point` and the `count - 1` before it can hold it: inside where the window in a granule a
    /// free node starts holds, and outside where each of those `count` windows' outsides holds. `union` describes it.
    private func unionWindow(
        definitions: [TimeAtom],
        count: Int,
        in granularity: Granularity,
        origin: Int,
        for point: Int,
        union: WindowUnion,
        member: (HeldGranule) throws(TimeOverflow) -> PointWindow
    ) throws(TimeOverflow) -> PointWindow {
        let start = table.makeNode()
        let any = try following(start, in: granularity, origin: origin)
        let inside = [.alignment(node: start, origin: origin, granularity)] + any.atoms
            + (try member(any)).membership(of: point)
        var granule = try holding(point, in: granularity, origin: origin)
        var chain = granule.atoms
        var members = [try member(granule)]
        for _ in 1..<max(count, 1) {
            granule = try preceding(granule, in: granularity, origin: origin)
            chain += granule.atoms
            members.append(try member(granule))
        }
        
        return try PointWindow(
            definitions: definitions + chain,
            conditions: inside,
            members: members,
            for: point,
            union: union
        )
    }
    
    /// The union of the windows `member` gives in the granules of `granularity` from their starts, each window starting
    /// in its granule and reaching into fewer than `count` granules: every granule admitted, or, where `range` is
    /// given, those starting from its `first` to its `last`, both included. Its nodes are made where it is read.
    private func windowUnion(
        definitions: [TimeAtom],
        count: Int,
        in granularity: Granularity,
        origin: Int,
        range: (first: Int, last: Int)?,
        member: @escaping (Int) throws(TimeOverflow) -> PointWindow
    ) -> WindowUnion {
        // The window starting at `start`, admitted as `range` admits it, its start on a node of its own.
        let admitted = { (start: Int) throws(TimeOverflow) -> (atoms: [TimeAtom], window: PointWindow) in
            let window = try member(start)
            guard let lower = window.lower, let upper = window.upper else { throw TimeOverflow() }
            
            var atoms = window.definitions
            var node = lower.node
            if lower.offset != 0 {
                node = self.table.makeNode()
                atoms += try self.pin(node, lower.offset, after: lower.node)
            }
            var conditions = window.conditions
            var exclusions = window.exclusions
            if let range {
                conditions += [
                    .difference(from: start, to: range.first, most: Bound(0)),
                    .difference(from: range.last, to: start, most: Bound(0))
                ]
                exclusions += [
                    [.difference(from: range.first, to: start, most: Bound(0, isStrict: true))],
                    [.difference(from: start, to: range.last, most: Bound(0, isStrict: true))]
                ]
            }
            
            return (atoms: atoms, window: PointWindow(
                conditions: conditions,
                exclusions: exclusions,
                lower: WindowEdge(node: node, offset: 0, isInclusive: lower.isInclusive),
                upper: upper
            ))
        }
        let around = { (node: Int) throws(TimeOverflow) -> WindowUnion.Around in
            let held = try self.holding(node, in: granularity, origin: origin)
            var granule = held
            var atoms = granule.atoms
            var holding: [PointWindow] = []
            for index in 0..<max(count, 1) {
                if index > 0 {
                    granule = try self.preceding(granule, in: granularity, origin: origin)
                    atoms += granule.atoms
                }
                let read = try admitted(granule.start)
                atoms += read.atoms
                holding.append(read.window)
            }
            let next = try admitted(held.end)
            
            return (atoms: atoms + next.atoms, holding: holding, next: next.window)
        }
        
        return WindowUnion(
            definitions: definitions,
            first: range?.first,
            around: around,
            starting: admitted,
            makeNode: { self.table.makeNode() }
        )
    }
    
    /// The least count of granules at least `shortest` long that together reach `reach`: where every window ends less
    /// than `reach` after the start of its granule, only the windows of the granule holding a point and of the
    /// `count - 1` before it can hold it.
    private func granuleCount(reaching reach: Int, shortest: Int) -> Int {
        max(1, (reach - 1) / shortest + 1)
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
    
    /// The granule before `granule`, one of `granularity`: a new node for its start, its end `granule`'s start.
    private func preceding(
        _ granule: HeldGranule,
        in granularity: Granularity,
        origin: Int
    ) throws(TimeOverflow) -> HeldGranule {
        let start = table.makeNode()
        let atoms: [TimeAtom] = [
            .alignment(node: start, origin: origin, granularity),
            .step(from: start, to: granule.start, origin: origin, .next(granularity))
        ] + (try spacing(from: start, to: granule.start, in: granularity))
        
        return HeldGranule(start: start, end: granule.start, atoms: atoms)
    }
    
    /// The granule starting at `start`, which is a start of `granularity`: a new node for its end, the next start.
    private func following(_ start: Int, in granularity: Granularity, origin: Int) throws(TimeOverflow) -> HeldGranule {
        let end = table.makeNode()
        let atoms: [TimeAtom] = [
            .alignment(node: end, origin: origin, granularity),
            .step(from: start, to: end, origin: origin, .next(granularity))
        ] + (try spacing(from: start, to: end, in: granularity))
        
        return HeldGranule(start: start, end: end, atoms: atoms)
    }
    
    /// How far apart two starts of `granularity` lie, one the next after the other: one granule, or, where a filter
    /// admits only some, at least the shortest granule.
    private func spacing(from start: Int, to end: Int, in granularity: Granularity) throws(TimeOverflow) -> [TimeAtom] {
        let lengths = try granularity.lengths()
        let least = TimeAtom.difference(from: end, to: start, most: Bound(try lengths.lowerBound.negated()))
        guard granularity.filter == nil else { return [least] }
        
        return [.difference(from: start, to: end, most: Bound(lengths.upperBound)), least]
    }
    
    /// The granule of `granularity` the span places after or before the one starting at `start`, which may be of a
    /// unit after the span's. Its distance from `start` is bound as well, so that the network sees it where the
    /// granules are not placed: exactly where every unit down from a key to the granule's holds its count in every
    /// granule and the key's granules have one length, and otherwise between the counts of the key's granules one
    /// fewer and one more than its number, each of the shortest and the longest.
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
            let isPreserved = stride(from: key.level + 1, through: granularity.unit.level, by: 1).allSatisfy { level in
                if case .constant = grid.calendar.units[level].per {
                    return true
                }
                
                return false
            }
            let shortest = try grid.instant(lengths.min() ?? 1)
            let longest = try grid.instant(lengths.max() ?? 1)
            if key.level == granularity.unit.level || isPreserved && grid.isAlike(key.level) {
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
    /// next granule where `to` is less than `from`. A part of a cycle whose unit's granules differ in length has no
    /// fixed place in the cycle's granule, so it is taken as the whole granule.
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
