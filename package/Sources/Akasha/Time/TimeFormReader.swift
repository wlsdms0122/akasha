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
        time.forms.map { window(of: $0, for: point) }
    }
    
    /// The window `form` allows `point`; one no placement meets, inside or out, where its numbers leave `Int`'s range.
    func window(of form: TimeForm, for point: Int) -> PointWindow {
        do {
            return try window(reading: form, for: point)
        } catch {
            return PointWindow(overflow: TimeOverflow())
        }
    }
    
    /// The union of windows `form` names, apart from any one point: that of a partial date, of a part list in any
    /// granule, or of a range of granules with a part list. `nil` for any other form.
    func union(of form: TimeForm) throws(TimeOverflow) -> WindowUnion? {
        switch form {
        case let .at(date, part):
            return try dateUnion(date, part: part)
            
        case let .offset(direction, anchor, offset, isOrdinal, part):
            guard !offset.isSingle, let part else { return nil }
            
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
            
            return try rangeUnion(
                from: placed.first,
                to: placed.last,
                definitions: placed.definitions,
                in: granularity,
                part: part,
                origin: frame.origin
            )
            
        case .bound:
            return nil
            
        case let .part(list):
            return try partUnion(list)
        }
    }
    
    /// The windows of `union` near `node` (`WindowChain`): those of the admitted granules that can hold it
    /// (`walk(_:around:)`), and the starts of those and of the next admitted granule's window.
    func chain(of union: WindowUnion, around node: Int) throws(TimeOverflow) -> WindowChain {
        let walk = try walk(union, around: node)
        var definitions = walk.atoms
        var holding: [PointWindow] = []
        var starts: [WindowChain.Start] = []
        for granule in walk.granules {
            let member = try member(of: union, at: granule.start, end: granule.end)
            let start = try start(of: member)
            definitions += member.definitions + start.atoms
            holding.append(PointWindow(
                conditions: member.conditions,
                exclusions: member.exclusions,
                lower: WindowEdge(node: member.lower.node, offset: member.lower.offset, isInclusive: true),
                upper: member.upper
            ))
            starts.append(start.start)
        }
        let next = try member(of: union, at: walk.granules[0].end, end: nil)
        let start = try start(of: next)
        
        return WindowChain(
            definitions: definitions + next.definitions + start.atoms,
            holding: holding,
            starts: starts + [start.start]
        )
    }
    
    /// The start of the window of `union`'s first admitted granule, as a chain of no window that holds a node; `nil`
    /// where an admitted granule starts before every instant.
    func earliest(of union: WindowUnion) throws(TimeOverflow) -> WindowChain? {
        guard let range = union.range else { return nil }
        
        let member = try member(of: union, at: range.first, end: nil)
        let start = try start(of: member)
        
        return WindowChain(definitions: member.definitions + start.atoms, holding: [], starts: [start.start])
    }
    
    /// The first instant of the window of `union`'s first admitted granule and the end of that of its last, where it
    /// has a range, and the atoms that place them, which hold in every placement. Its windows are disjoint and in
    /// order, so it holds the instants between them that the union without its range holds.
    func bounds(
        of union: WindowUnion
    ) throws(TimeOverflow) -> (definitions: [TimeAtom], lower: WindowEdge, upper: WindowEdge)? {
        guard let range = union.range else { return nil }
        
        let unranged = WindowUnion(
            definitions: [],
            granularity: union.granularity,
            origin: union.origin,
            count: union.count,
            range: nil,
            edges: union.edges
        )
        let first = try member(of: unranged, at: range.first, end: nil)
        let last = try member(of: unranged, at: range.last, end: nil)
        
        return (
            definitions: first.definitions + last.definitions,
            lower: WindowEdge(node: first.lower.node, offset: first.lower.offset, isInclusive: true),
            upper: last.upper
        )
    }
    
    /// The instants every one of `unions` holds, each read without its range (`bounds(of:)`): their windows lie at
    /// fixed instants past one node, so they repeat after the period common to every granularity they read, and each
    /// stretch they share in one period is a union of one window in each granule of that period. `nil` where their
    /// calendars' starts lie no fixed distance apart, so they share no period, or where their windows in it pass
    /// `period_windows`.
    func intersection(of unions: [WindowUnion]) throws(TimeOverflow) -> [WindowUnion]? {
        var periodic: [PeriodicUnion] = []
        var roots = Set<Int>()
        for union in unions {
            let read = try self.periodic(union)
            roots.formUnion(read.roots)
            periodic.append(read.union)
        }
        guard
            roots.count == 1,
            let root = roots.first,
            let grid = frames.values.first(where: { $0.origin == root })?.grid
        else {
            ResourceLimits.current.record([.periodWindows])
            
            return nil
        }
        
        var period = Periodicity(count: 1, length: 1)
        do {
            period = try period.common(with: grid.tick)
            for granularity in periodic.flatMap(\.granularities) {
                period = try period.common(with: granularity)
            }
        } catch {
            ResourceLimits.current.record([.periodWindows])
            
            return nil
        }
        let length = period.length
        var count = 0
        for union in periodic {
            count = (try? count.adding(try union.windowCount(over: length))) ?? .max
        }
        guard ResourceLimits.current.allows(count, within: .periodWindows) else { return nil }
        
        var shared = [(start: 0, end: length)]
        for union in periodic {
            shared = Self.intersecting(shared, try union.windows(from: 0, to: length))
        }
        let lattice = Granularity(
            grid: grid,
            unit: .cycle(level: grid.levelCount - 1, per: length / grid.tick, startIndex: 0)
        )
        
        return shared.map { window in
            WindowUnion(
                definitions: [],
                granularity: lattice,
                origin: root,
                count: 1,
                range: nil,
                edges: .part(from: window.start, to: window.end, isToFromEnd: false)
            )
        }
    }
    
    /// The node whose time less `origin` is `point`'s personal time, and the atoms that place it, which hold in every
    /// placement: `point`'s own node where it is read from `origin`.
    func node(at point: PersonalPoint, from origin: Int) -> (node: Int, atoms: [TimeAtom]) {
        guard point.origin != origin else { return (node: point.node, atoms: []) }
        
        let node = table.makeNode()
        let link = DifferenceLink(
            from: origin,
            to: node,
            baseFrom: point.origin,
            baseTo: point.node,
            range: DistanceRange(least: Bound(0), most: Bound(0))
        )
        
        return (node: node, atoms: [.link(link)])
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
            return try crossWindow(part, after: start).window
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
    
    private func window(reading form: TimeForm, for point: Int) throws(TimeOverflow) -> PointWindow {
        if let union = try union(of: form) {
            return try window(of: union, for: point)
        }
        
        switch form {
        case let .at(date, part):
            return try dateWindow(date, part: part)
            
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
            return try window(of: try partUnion(list), for: point)
        }
    }
    
    /// A full date names a granule from the calendar's start, a date with an era from the first granule of the era,
    /// the granule of the first unit holding the era's start; a partial date is a union (`dateUnion(_:part:)`).
    private func dateWindow(_ date: CalendarDate, part: PartList?) throws(TimeOverflow) -> PointWindow {
        let read = try numbers(of: date, part: part)
        let grid = read.frame.grid
        var base = read.frame.origin
        var definitions: [TimeAtom] = []
        if let held = try eraGranule(of: date, calendar: read.calendar, in: read.frame) {
            definitions = held.atoms
            base = held.start
        }
        let offset = try grid.start(of: read.known)
        if let part, part.calendar != nil {
            let start = table.makeNode()
            let pinned = try pin(start, try grid.instant(offset), after: base)
            
            return try crossWindow(part, after: start).adding(definitions + pinned).window
        }
        
        let from = try grid.instant(try offset.adding(read.window.from))
        let to = try grid.instant(try offset.adding(read.window.to))
        
        return PointWindow(
            definitions: definitions,
            lower: WindowEdge(node: base, offset: from, isInclusive: true),
            upper: WindowEdge(node: base, offset: to, isInclusive: false)
        )
    }
    
    /// A partial date names one granule in each granule of the unit above its first that holds its numbers, those
    /// `GranuleFilter` admits where the parents' children differ; its window, or that of its part list, may run past
    /// that granule into a few after it. `nil` for a full date.
    private func dateUnion(_ date: CalendarDate, part: PartList?) throws(TimeOverflow) -> WindowUnion? {
        let read = try numbers(of: date, part: part)
        guard read.coarsest > 0 else { return nil }
        
        let grid = read.frame.grid
        let known = read.known
        let finest = read.coarsest + known.count - 1
        var offset = 0
        for level in read.coarsest...finest {
            offset = try offset.adding(try grid.offset(before: known[level - read.coarsest], level: level))
        }
        let parent = read.coarsest - 1
        let filter = grid.isAlike(parent) ? nil : GranuleFilter(leastChildren: known[0] + 1)
        let filtered = Granularity(grid: grid, unit: .chain(level: parent), filter: filter)
        var reach = try grid.instant(read.window.to)
        var edges = WindowUnion.Edges.part(
            from: try grid.instant(try offset.adding(read.window.from)),
            to: try grid.instant(try offset.adding(read.window.to)),
            isToFromEnd: false
        )
        if let part, part.calendar != nil {
            reach = try crossReach(part)
            edges = .cross(part, offset: try grid.instant(offset))
        }
        // A parent with the date's child is at least `offset` and the child's length long, so the window of the j-th
        // parent before the one holding the point reaches it only where j - 1 shortest parents fall short of `excess`.
        let shortest = try filtered.lengths().lowerBound
        let excess = try reach.subtracting(try grid.instant(read.length))
        let count = min(
            granuleCount(reaching: try grid.instant(offset).adding(reach), shortest: shortest),
            excess > 0 ? granuleCount(reaching: excess, shortest: shortest) + 1 : 1
        )
        
        return WindowUnion(
            definitions: [],
            granularity: filtered,
            origin: read.frame.origin,
            count: count,
            range: nil,
            edges: edges
        )
    }
    
    /// The numbers `date` gives, from the unit at `coarsest` on, the length of the granule of the last, and the
    /// window of `part` in it where `part` is of the date's calendar, or the whole granule.
    private func numbers(
        of date: CalendarDate,
        part: PartList?
    ) throws(TimeOverflow) -> (
        calendar: String?,
        frame: CalendarFrame,
        known: [Int],
        coarsest: Int,
        length: Int,
        window: PartWindow
    ) {
        let calendar = date.calendar ?? reference
        let frame = try frame(calendar)
        let positions = try frame.grid.positions(of: date)
        guard let coarsest = positions.firstIndex(where: { $0 != nil }) else { throw TimeOverflow() }
        
        let known = positions.compactMap { $0 }
        let finest = coarsest + known.count - 1
        let length = frame.grid.length(finest, at: known[known.count - 1])
        var window = PartWindow(from: 0, to: length, isToFromEnd: false)
        if let part, part.calendar == nil {
            window = try partWindow(part.parts, in: frame.grid, unit: .chain(level: finest), length: length)
        }
        
        return (calendar: calendar, frame: frame, known: known, coarsest: coarsest, length: length, window: window)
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
            return try crossWindow(part, after: granule.start).adding(definitions).window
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
    
    /// The granules from `first` to `last`, both included, or the window of the part list in one of them, a union
    /// (`rangeUnion(from:to:definitions:in:part:origin:)`).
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
        
        let union = try rangeUnion(
            from: first,
            to: last,
            definitions: definitions,
            in: granularity,
            part: part,
            origin: origin
        )
        
        return try window(of: union, for: point)
    }
    
    /// The windows of the part list in the granules from `first` to `last`, both included. One that runs into the
    /// next granule reaches no further, and one of another calendar no further than `crossReach` reaches.
    private func rangeUnion(
        from first: HeldGranule,
        to last: HeldGranule,
        definitions: [TimeAtom],
        in granularity: Granularity,
        part: PartList,
        origin: Int
    ) throws(TimeOverflow) -> WindowUnion {
        let shortest = try granularity.lengths().lowerBound
        let count: Int
        let edges: WindowUnion.Edges
        if part.calendar != nil {
            count = granuleCount(reaching: try crossReach(part), shortest: shortest)
            edges = .cross(part, offset: 0)
        } else {
            let grid = granularity.grid
            let window = try partWindow(part.parts, in: grid, unit: granularity.unit, length: nil)
            let to = try grid.instant(window.to)
            count = (window.isToFromEnd ? to > 0 : to > shortest) ? 2 : 1
            edges = .part(from: try grid.instant(window.from), to: to, isToFromEnd: window.isToFromEnd)
        }
        
        return WindowUnion(
            definitions: definitions,
            granularity: granularity,
            origin: origin,
            count: count,
            range: (first: first.start, last: last.start),
            edges: edges
        )
    }
    
    /// The window of the part list in any granule of its unit. One that runs into the next granule reaches no further.
    private func partUnion(_ list: PartList) throws(TimeOverflow) -> WindowUnion {
        let frame = try frame(list.calendar)
        let unit = try gridUnit(of: list, in: frame.grid)
        let granularity = Granularity(grid: frame.grid, unit: unit)
        let window = try partWindow(list.parts, in: frame.grid, unit: unit, length: nil)
        let to = try frame.grid.instant(window.to)
        let shortest = try granularity.lengths().lowerBound
        let isRunningOn = window.isToFromEnd || to > shortest
        
        return WindowUnion(
            definitions: [],
            granularity: granularity,
            origin: frame.origin,
            count: isRunningOn ? 2 : 1,
            range: nil,
            edges: .part(from: try frame.grid.instant(window.from), to: to, isToFromEnd: window.isToFromEnd)
        )
    }
    
    /// The first window of a part list of another calendar that starts at or after `formStart`.
    private func crossWindow(_ list: PartList, after formStart: Int) throws(TimeOverflow) -> WindowMember {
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
        
        return WindowMember(
            definitions: atoms,
            lower: (node: previous.end, offset: from),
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
    
    /// The window `union` allows `point`: where each of its windows stays in its granule, the window of the admitted
    /// granule holding it; otherwise inside where the window of an admitted granule a free node starts holds it, and
    /// outside where the windows of the admitted granules that can hold it (`walk(_:around:)`) each miss it.
    private func window(of union: WindowUnion, for point: Int) throws(TimeOverflow) -> PointWindow {
        let walk = try walk(union, around: point)
        guard union.count > 1 else {
            let held = walk.granules[0]
            let member = try member(of: union, at: held.start, end: held.end)
            
            return member.adding(union.definitions + walk.atoms).window
        }
        
        let start = table.makeNode()
        let any = try following(start, in: union.granularity, origin: union.origin)
        let inside = [.alignment(node: start, origin: union.origin, union.granularity)] + any.atoms
            + (try member(of: union, at: any.start, end: any.end)).window.membership(of: point)
        var members: [PointWindow] = []
        for granule in walk.granules {
            members.append(try member(of: union, at: granule.start, end: granule.end).window)
        }
        
        return try PointWindow(
            definitions: union.definitions + walk.atoms,
            conditions: inside,
            members: members,
            for: point
        )
    }
    
    /// The admitted granules of `union` whose windows can hold `node`: the one holding it and the `count - 1` before
    /// it, latest first, and the atoms that place them. Admitted starts lie at least the shortest granule apart, so
    /// the window of one before those ends before `node`.
    private func walk(
        _ union: WindowUnion,
        around node: Int
    ) throws(TimeOverflow) -> (granules: [HeldGranule], atoms: [TimeAtom]) {
        let granularity = union.granularity
        var granule = try holding(node, in: granularity, origin: union.origin)
        var granules = [granule]
        var atoms = granule.atoms
        for _ in 1..<max(union.count, 1) {
            granule = try preceding(granule, in: granularity, origin: union.origin)
            granules.append(granule)
            atoms += granule.atoms
        }
        
        return (granules: granules, atoms: atoms)
    }
    
    /// The window of `union` in its admitted granule starting at `start` and ending at `end`, a new node where `nil`,
    /// admitted where `union`'s `range` admits the granule.
    private func member(of union: WindowUnion, at start: Int, end: Int?) throws(TimeOverflow) -> WindowMember {
        var member: WindowMember
        switch union.edges {
        case let .part(from, to, isToFromEnd):
            var definitions: [TimeAtom] = []
            var upper = start
            if isToFromEnd, let end {
                upper = end
            } else if isToFromEnd {
                let granule = try following(start, in: union.granularity, origin: union.origin)
                definitions = granule.atoms
                upper = granule.end
            }
            member = WindowMember(
                definitions: definitions,
                lower: (node: start, offset: from),
                upper: WindowEdge(node: upper, offset: to, isInclusive: false)
            )
            
        case let .cross(list, offset):
            guard offset != 0 else {
                member = try crossWindow(list, after: start)
                break
            }
            
            let base = table.makeNode()
            member = try crossWindow(list, after: base).adding(try pin(base, offset, after: start))
        }
        guard let range = union.range else { return member }
        
        return member.admitted(
            where: [
                .difference(from: start, to: range.first, most: Bound(0)),
                .difference(from: range.last, to: start, most: Bound(0))
            ],
            unless: [
                [.difference(from: range.first, to: start, most: Bound(0, isStrict: true))],
                [.difference(from: start, to: range.last, most: Bound(0, isStrict: true))]
            ]
        )
    }
    
    /// The first instant of `member` as a node of its own, pinned to its lower edge where that lies at an offset from
    /// its node, and the atoms that pin it.
    private func start(of member: WindowMember) throws(TimeOverflow) -> (start: WindowChain.Start, atoms: [TimeAtom]) {
        var node = member.lower.node
        var atoms: [TimeAtom] = []
        if member.lower.offset != 0 {
            node = table.makeNode()
            atoms = try pin(node, member.lower.offset, after: member.lower.node)
        }
        
        return (start: (node: node, conditions: member.conditions, exclusions: member.exclusions), atoms: atoms)
    }
    
    /// `union` at instants past the node its calendar's start lies a fixed distance past, and the nodes the starts of
    /// the calendars it reads lie fixed distances past: one, or two where its part list's calendar's start lies no
    /// fixed distance past that node.
    private func periodic(_ union: WindowUnion) throws(TimeOverflow) -> (union: PeriodicUnion, roots: [Int]) {
        let root = frames.values.first { $0.origin == union.origin }?.root ?? (node: union.origin, offset: 0)
        switch union.edges {
        case let .part(from, to, isToFromEnd):
            return (
                union: PeriodicUnion(
                    granularity: union.granularity,
                    start: root.offset,
                    count: union.count,
                    edges: .part(from: from, to: to, isToFromEnd: isToFromEnd)
                ),
                roots: [root.node]
            )
            
        case let .cross(list, offset):
            let frame = try frame(list.calendar)
            let unit = try gridUnit(of: list, in: frame.grid)
            let window = try partWindow(list.parts, in: frame.grid, unit: unit, length: nil)
            let edges = PeriodicUnion.Edges.cross(
                offset: offset,
                granularity: Granularity(grid: frame.grid, unit: unit),
                start: frame.root.offset,
                from: try frame.grid.instant(window.from),
                to: try frame.grid.instant(window.to),
                isToFromEnd: window.isToFromEnd
            )
            
            return (
                union: PeriodicUnion(
                    granularity: union.granularity,
                    start: root.offset,
                    count: union.count,
                    edges: edges
                ),
                roots: [root.node, frame.root.node]
            )
        }
    }
    
    /// The instants both `first` and `second` hold, each windows disjoint and in order, as such windows, those that
    /// meet merged into one.
    private static func intersecting(
        _ first: [(start: Int, end: Int)],
        _ second: [(start: Int, end: Int)]
    ) -> [(start: Int, end: Int)] {
        var shared: [(start: Int, end: Int)] = []
        var (index, other) = (0, 0)
        while index < first.count, other < second.count {
            let start = max(first[index].start, second[other].start)
            let end = min(first[index].end, second[other].end)
            if start < end {
                if let last = shared.last, last.end == start {
                    shared[shared.count - 1].end = end
                } else {
                    shared.append((start: start, end: end))
                }
            }
            if first[index].end < second[other].end {
                index += 1
            } else {
                other += 1
            }
        }
        
        return shared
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
