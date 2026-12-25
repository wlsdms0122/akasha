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
    /// The world's calendars, by id.
    private let frames: [String: CalendarFrame]
    private let reference: String?
    /// The stops that lie past every instant in some history, near which no granule lies then.
    private let stops: PickedStopTable
    
    // MARK: - Initializer
    init(
        table: PointTable,
        frames: [String: CalendarFrame],
        reference: String?,
        stops: PickedStopTable = PickedStopTable(stops: [:])
    ) {
        self.table = table
        self.frames = frames
        self.reference = reference
        self.stops = stops
    }
    
    // MARK: - Public
    /// One window for each form of `time`, all of which hold.
    func windows(of time: Time, for point: Int) -> [PointWindow] {
        time.forms.map { window(of: $0, for: point) }
    }
    
    /// The window `form` allows `point`.
    func window(of form: TimeForm, for point: Int) -> PointWindow {
        if let union = union(of: form) {
            return window(of: union, for: point)
        }
        
        switch form {
        case let .at(date, part):
            return dateWindow(date, part: part)
            
        case let .offset(direction, anchor, offset, isOrdinal, part):
            return offsetWindow(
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
            return window(of: partUnion(list), for: point)
        }
    }
    
    /// The union of windows `form` names, apart from any one point: that of a partial date, of a part list in any
    /// granule, or of a range of granules with a part list. `nil` for any other form.
    func union(of form: TimeForm) -> WindowUnion? {
        switch form {
        case let .at(date, part):
            return dateUnion(date, part: part)
            
        case let .offset(direction, anchor, offset, isOrdinal, part):
            guard !offset.isSingle, let part else { return nil }
            
            let frame = frame(offset.least.calendar)
            let measure = SpanMeasure(offset.least, in: frame.grid, isOrdinal: isOrdinal)
            let granularity = Granularity(grid: frame.grid, unit: measure.unit)
            let placed = granules(
                placing: offset,
                direction,
                after: anchor,
                isOrdinal: isOrdinal,
                in: granularity,
                origin: frame.origin
            )
            
            return rangeUnion(
                from: placed.first,
                to: placed.last,
                definitions: placed.definitions,
                in: granularity,
                part: part,
                frame: frame
            )
            
        case .bound:
            return nil
            
        case let .part(list):
            return partUnion(list)
        }
    }
    
    /// The windows of `union` near `node` (`WindowChain`): those of the admitted granules that can hold it
    /// (`walk(_:around:)`), and the starts of those and of the next admitted granule's window.
    func chain(of union: WindowUnion, around node: Int) -> WindowChain {
        let walk = walk(union, around: node)
        var definitions = walk.atoms
        var holding: [PointWindow] = []
        var starts: [WindowChain.Start] = []
        for granule in walk.granules {
            let member = member(of: union, at: granule.start, end: granule.end)
            let start = start(of: member)
            definitions += member.definitions + start.atoms
            holding.append(PointWindow(
                conditions: member.conditions,
                exclusions: member.exclusions,
                lower: WindowEdge(node: member.lower.node, offset: member.lower.offset, isInclusive: true),
                upper: member.upper
            ))
            starts.append(start.start)
        }
        let next = member(of: union, at: walk.granules[0].end, end: nil)
        let start = start(of: next)
        
        return WindowChain(
            definitions: definitions + next.definitions + start.atoms,
            holding: holding,
            starts: starts + [start.start]
        )
    }
    
    /// The start of the window of `union`'s first admitted granule, as a chain of no window that holds a node; `nil`
    /// where an admitted granule starts before every instant.
    func earliest(of union: WindowUnion) -> WindowChain? {
        guard let range = union.range else { return nil }
        
        let member = member(of: union, at: range.first, end: nil)
        let start = start(of: member)
        
        return WindowChain(definitions: member.definitions + start.atoms, holding: [], starts: [start.start])
    }
    
    /// The first instant of the window of `union`'s first admitted granule and the end of that of its last, where it
    /// has a range, and the atoms that place them, which hold in every placement. Its windows are disjoint and in
    /// order, so it holds the instants between them that the union without its range holds.
    func bounds(
        of union: WindowUnion
    ) -> (definitions: [TimeAtom], lower: WindowEdge, upper: WindowEdge)? {
        guard let range = union.range else { return nil }
        
        let unranged = WindowUnion(
            definitions: [],
            granularity: union.granularity,
            frame: union.frame,
            count: union.count,
            range: nil,
            edges: union.edges
        )
        let first = member(of: unranged, at: range.first, end: nil)
        let last = member(of: unranged, at: range.last, end: nil)
        
        return (
            definitions: first.definitions + last.definitions,
            lower: WindowEdge(node: first.lower.node, offset: first.lower.offset, isInclusive: true),
            upper: last.upper
        )
    }
    
    /// The instants every one of `unions` holds, each read without its range (`bounds(of:)`): their windows lie at
    /// fixed instants past one root's start, so they repeat after the period common to every granularity they read,
    /// and each stretch they share in one period is a union of one window in each granule of that period. `nil` where
    /// their calendars have no one root, so they share no period, or where their windows in it pass `period_windows`.
    func intersection(of unions: [WindowUnion]) -> [WindowUnion]? {
        var periodic: [PeriodicUnion] = []
        var roots = Set<String>()
        for union in unions {
            let read = self.periodic(union)
            roots.formUnion(read.roots)
            periodic.append(read.union)
        }
        guard
            roots.count == 1,
            let root = roots.first,
            let frame = frames[root]
        else {
            ResourceLimits.current.record([.periodWindows])
            
            return nil
        }
        
        var period = Periodicity(count: 1, length: 1).common(with: frame.grid.tick)
        for granularity in periodic.flatMap(\.granularities) {
            period = period.common(with: granularity)
        }
        let length = period.length
        var count: BigInteger = 0
        for union in periodic {
            count += union.windowCount(over: length)
        }
        guard ResourceLimits.current.allows(count, within: .periodWindows) else { return nil }
        
        var shared = [(start: BigInteger.zero, end: length)]
        for union in periodic {
            shared = Self.intersecting(shared, union.windows(from: 0, to: length))
        }
        let lattice = Granularity(
            grid: frame.grid,
            unit: .cycle(level: frame.grid.levelCount - 1, per: length / frame.grid.tick, startIndex: 0)
        )
        
        return shared.map { window in
            WindowUnion(
                definitions: [],
                granularity: lattice,
                frame: frame,
                count: 1,
                range: nil,
                edges: .part(from: window.start, to: window.end, closing: nil)
            )
        }
    }
    
    /// The node at the edge, a node of its own `offset` after the edge's node unless that is 0.
    func placing(_ edge: WindowEdge) -> (node: Int, atoms: [TimeAtom]) {
        guard edge.offset != 0 else { return (node: edge.node, atoms: []) }
        
        let node = table.makeNode()
        
        return (node: node, atoms: pin(node, edge.offset, after: edge.node))
    }
    
    /// The instants two windows of world time both hold; `nil` where the instants two unions of them share are not read
    /// (`intersection(of:)`). A union with a range is read without it between its bounds (`bounds(of:)`), so it is the
    /// one its window has.
    func intersection(of first: StageWindow, _ second: StageWindow) -> StageWindow? {
        var definitions = first.definitions + second.definitions
        var lowers = first.lowers + second.lowers
        var uppers = first.uppers + second.uppers
        var unions = first.unions ?? second.unions
        if let own = first.unions, let others = second.unions {
            for bounds in (own + others).compactMap({ self.bounds(of: $0) }) {
                let lower = placing(bounds.lower)
                let upper = placing(bounds.upper)
                definitions += bounds.definitions + lower.atoms + upper.atoms
                lowers.append((node: lower.node, isInclusive: bounds.lower.isInclusive))
                uppers.append((node: upper.node, isInclusive: bounds.upper.isInclusive))
            }
            var shared: [WindowUnion] = []
            for union in own {
                for other in others {
                    guard let both = intersection(of: [union, other]) else { return nil }
                    
                    shared += both
                }
            }
            unions = shared
        }
        
        return StageWindow(definitions: definitions, lowers: lowers, uppers: uppers, unions: unions)
    }
    
    /// The node whose time less `origin` is `point`'s personal time, and the constraint that places it, which holds in
    /// every placement: `point`'s own node where it is read from `origin`. A point at a stop that lies past every
    /// instant leaves it free.
    func node(at point: PersonalPoint, from origin: Int) -> (node: Int, definition: TimeConstraint) {
        guard point.origin != origin else { return (node: point.node, definition: .always) }
        
        let node = table.makeNode()
        let placed = TimeConstraint(placing(node, at: point, from: origin))
        
        let definition = stops.unpicked(point.node).or(placed)
        
        return (node: node, definition: TimeConstraint(formula: definition.formula))
    }
    
    /// A node at the instant of `node`, for the granules near it to be counted from, and the constraint that places it,
    /// which holds in every placement: one of its own, free where `node` is a stop that lies past every instant.
    func instant(of node: Int) -> (node: Int, definition: TimeConstraint) {
        let unpicked = stops.unpicked(node)
        guard !unpicked.isNever else { return (node: node, definition: .always) }
        
        let instant = table.makeNode()
        
        let definition = unpicked.or(TimeConstraint([
            .difference(from: node, to: instant, most: Bound(0)),
            .difference(from: instant, to: node, most: Bound(0))
        ]))
        
        return (node: instant, definition: TimeConstraint(formula: definition.formula))
    }
    
    /// Where the time of `node` less `origin` is `point`'s personal time.
    func placing(_ node: Int, at point: PersonalPoint, from origin: Int) -> [TimeAtom] {
        guard point.origin != origin else {
            return [
                .difference(from: point.node, to: node, most: Bound(0)),
                .difference(from: node, to: point.node, most: Bound(0))
            ]
        }
        
        return [.link(DifferenceLink(
            from: origin,
            to: node,
            baseFrom: point.origin,
            baseTo: point.node,
            range: DistanceRange(least: Bound(0), most: Bound(0))
        ))]
    }
    
    /// The granule the span places after the one holding `anchor`, or for a range the granules from the one its
    /// `least` places to the one its `most` places, as an offset places them.
    func window(placing range: SpanRange, after anchor: Anchor, for point: Int) -> PointWindow {
        offsetWindow(.after, anchor: anchor, offset: range, isOrdinal: false, part: nil, for: point)
    }
    
    func node(of anchor: Anchor) -> Int {
        table.node(.event(anchor.event, anchor.point == .start ? .start : .end))
    }
    
    /// How ages are counted in the calendar. `nil` in a world without a reference calendar, which counts none, and
    /// where the granules of its first unit differ, or those of its `age`'s unit do, where ages are not counted here.
    func ageCount(in calendar: String?) -> AgeCount? {
        guard calendar != nil || reference != nil else { return nil }
        
        let frame = frame(calendar)
        let grid = frame.grid
        guard grid.isAlike(0) else { return nil }
        
        let length = grid.instant(grid.length(0, at: 0))
        guard let age = grid.calendar.age else {
            return AgeCount(length: length, first: 0, granularity: nil, calendarOrigin: frame.origin)
        }
        guard let level = grid.calendar.unitIndex(named: age.unit), grid.isAlike(level) else { return nil }
        
        return AgeCount(
            length: length,
            first: BigInteger(age.first),
            granularity: Granularity(grid: grid, unit: .chain(level: level)),
            calendarOrigin: frame.origin
        )
    }
    
    /// The age in the first granule of an age counted in the calendar: its `age`'s `first`, and 0 without `age` or in a
    /// world without a reference calendar.
    func firstAge(in calendar: String?) -> BigInteger {
        guard calendar != nil || reference != nil else { return 0 }
        
        return BigInteger(frame(calendar).grid.calendar.age?.first ?? 0)
    }
    
    /// The granule of `count`'s unit that holds `origin`, a stage's personal origin, whose start ages are counted from
    /// (`AgeCount`); `nil` where `count` has no unit and ages are counted from `origin` itself.
    func ageBase(of origin: Int, counted count: AgeCount) -> HeldGranule? {
        guard let granularity = count.granularity else { return nil }
        
        return holding(origin, in: granularity, origin: count.calendarOrigin)
    }
    
    /// How long the span lasts, and a range at least as long as its `least` lasts and less than its `most` lasts.
    func lasting(_ range: SpanRange) -> DistanceRange {
        DistanceRange(least: lasting(range.least).least, most: lasting(range.most).most)
    }
    
    /// The node a date's granule starts after and how far after it: a calendar's or an era's start is placed at the
    /// start of its date's granule.
    func start(of date: CalendarDate) -> WindowEdge {
        let frame = frame(date.calendar)
        let positions = frame.grid.positions(of: date).compactMap { $0 }
        
        return WindowEdge(
            node: frame.origin,
            offset: frame.grid.instant(frame.grid.start(of: positions)),
            isInclusive: true
        )
    }
    
    /// The granule `form` names of `span`'s calendar, of the span's unit or a unit after it: that of an `at` form's
    /// full date, with or without an era, or of an offset form. `nil` where the form names none such, as a bound form,
    /// a part form and a partial date do.
    func granule(of form: TimeForm, atOrAfterUnitOf span: Span) -> FormGranule? {
        guard let calendar = span.calendar ?? reference else { preconditionFailure("a span's calendar is the world's") }
        
        let unit = SpanMeasure(span, in: frame(calendar).grid, isOrdinal: false).unit
        switch form {
        case let .at(date, part):
            guard (date.calendar ?? reference) == calendar else { return nil }
            
            return dateGranule(date, part: part, calendar: calendar, atOrAfter: unit)
            
        case let .offset(direction, anchor, offset, isOrdinal, part):
            guard (offset.least.calendar ?? reference) == calendar else { return nil }
            
            return offsetGranule(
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
    func granule(holding point: Int, inUnitOf span: Span) -> FormGranule {
        guard let calendar = span.calendar ?? reference else { preconditionFailure("a span's calendar is the world's") }
        
        let frame = frame(calendar)
        let unit = SpanMeasure(span, in: frame.grid, isOrdinal: false).unit
        let held = holding(point, in: Granularity(grid: frame.grid, unit: unit), origin: frame.origin)
        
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
    func window(of granule: FormGranule, at start: Int) -> PointWindow {
        if let part = granule.part, part.calendar != nil {
            return crossWindow(part, after: start).window
        }
        
        let granularity = granule.granularity
        let held = following(start, in: granularity, origin: granule.frame.origin)
        
        return window(
            in: held,
            of: granularity,
            part: granule.part,
            origin: granule.frame.origin,
            definitions: held.atoms
        )
    }
    
    /// The window `granule`'s form gives in the granules of its unit from the one starting at `first` to the one
    /// starting at `last`, both included, each a start of that unit: those granules, or the window of its part list
    /// in any of them. It is empty where `first` is after `last`.
    func window(
        of granule: FormGranule,
        from first: Int,
        to last: Int,
        for point: Int
    ) -> PointWindow {
        guard first != last else { return window(of: granule, at: first) }
        
        let granularity = granule.granularity
        let origin = granule.frame.origin
        let near = following(first, in: granularity, origin: origin)
        let far = following(last, in: granularity, origin: origin)
        
        return rangeWindow(
            from: near,
            to: far,
            definitions: near.atoms + far.atoms,
            in: granularity,
            part: granule.part,
            frame: granule.frame,
            for: point
        )
    }
    
    /// The granularities `granule`'s part list reads, one for each part's unit, on the part list's calendar or else on
    /// the granule's; empty without a part list.
    func granularities(of granule: FormGranule) -> [Granularity] {
        guard let list = granule.part else { return [] }
        
        let grid = list.calendar == nil ? granule.frame.grid : frame(list.calendar).grid
        var granularities: [Granularity] = []
        for name in list.parts {
            guard let part = grid.calendar.part(named: name.text) else {
                preconditionFailure("\(name.text) names no part of the calendar")
            }
            
            granularities.append(Granularity(grid: grid, unit: grid.unit(named: part.of)))
        }
        
        return granularities
    }
    
    /// The granule of `granule`'s unit that `measure`, a span of its calendar, places after or before it, with its
    /// numbers within its parents from the span's unit down to its own.
    func granule(
        placing measure: SpanMeasure,
        _ direction: TimeDirection,
        from granule: FormGranule
    ) -> HeldGranule {
        placed(after: granule.start, measure, in: granule.granularity, direction, origin: granule.frame.origin)
    }
    
    // MARK: - Private
    /// How long the span lasts: at least the sum over its keys of the number times the key's shortest granule, and
    /// less than the sum times the longest plus the longest granule of its unit.
    private func lasting(_ span: Span) -> DistanceRange {
        let frame = frame(span.calendar)
        let measure = SpanMeasure(span, in: frame.grid, isOrdinal: false)
        var least: BigInteger = 0
        var most = Granularity(grid: frame.grid, unit: measure.unit).lengths().upperBound
        for member in span.object.members where member.name != "calendar" {
            guard
                case let .number(number) = member.value,
                let count = number.integer,
                let lengths = frame.grid.calendar.lengths(of: member.name)
            else {
                preconditionFailure("a span's member is not an integer of a unit or cycle of its calendar")
            }
            
            least += frame.grid.instant(lengths.lowerBound * BigInteger(count))
            most += frame.grid.instant(lengths.upperBound * BigInteger(count))
        }
        
        return DistanceRange(least: Bound(least), most: Bound(most, isStrict: true))
    }
    
    /// A full date names a granule from the calendar's start, a date with an era from the first granule of the era,
    /// the granule of the first unit holding the era's start; a partial date is a union (`dateUnion(_:part:)`).
    private func dateWindow(_ date: CalendarDate, part: PartList?) -> PointWindow {
        let read = numbers(of: date, part: part)
        let grid = read.frame.grid
        var base = read.frame.origin
        var definitions: [TimeAtom] = []
        if let held = eraGranule(of: date, calendar: read.calendar, in: read.frame) {
            definitions = held.atoms
            base = held.start
        }
        let offset = grid.start(of: read.known)
        if let part, part.calendar != nil {
            let start = table.makeNode()
            let pinned = pin(start, grid.instant(offset), after: base)
            
            return crossWindow(part, after: start).adding(definitions + pinned).window
        }
        
        let from = grid.instant(offset + read.window.from)
        let to = grid.instant(offset + read.window.to)
        
        return PointWindow(
            definitions: definitions,
            lower: WindowEdge(node: base, offset: from, isInclusive: true),
            upper: WindowEdge(node: base, offset: to, isInclusive: false)
        )
    }
    
    /// A partial date names one granule in each granule of the unit above its first that holds its numbers, those
    /// `GranuleFilter` admits where the parents' children differ; its window, or that of its part list, may run past
    /// that granule into a few after it. `nil` for a full date.
    private func dateUnion(_ date: CalendarDate, part: PartList?) -> WindowUnion? {
        let read = numbers(of: date, part: part)
        guard read.coarsest > 0 else { return nil }
        
        let grid = read.frame.grid
        let known = read.known
        let finest = read.coarsest + known.count - 1
        var offset: BigInteger = 0
        for level in read.coarsest...finest {
            offset += grid.offset(before: known[level - read.coarsest], level: level)
        }
        let parent = read.coarsest - 1
        let filter = grid.isAlike(parent) ? nil : GranuleFilter(leastChildren: Int(known[0]) + 1)
        let filtered = Granularity(grid: grid, unit: .chain(level: parent), filter: filter)
        var reach = grid.instant(read.window.to)
        var edges = WindowUnion.Edges.part(
            from: grid.instant(offset + read.window.from),
            to: grid.instant(offset + read.window.to),
            closing: nil
        )
        if let part, part.calendar != nil {
            reach = crossReach(part)
            edges = .cross(part, offset: grid.instant(offset))
        }
        // A parent with the date's child is at least `offset` and the child's length long, so the window of the j-th
        // parent before the one holding the point reaches it only where j - 1 shortest parents fall short of `excess`.
        let shortest = filtered.lengths().lowerBound
        let excess = reach - grid.instant(read.length)
        let count = min(
            granuleCount(reaching: grid.instant(offset) + reach, shortest: shortest),
            excess > 0 ? granuleCount(reaching: excess, shortest: shortest) + 1 : 1
        )
        
        return WindowUnion(
            definitions: [],
            granularity: filtered,
            frame: read.frame,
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
    ) -> (
        calendar: String?,
        frame: CalendarFrame,
        known: [BigInteger],
        coarsest: Int,
        length: BigInteger,
        window: PartWindow
    ) {
        let calendar = date.calendar ?? reference
        let frame = frame(calendar)
        let positions = frame.grid.positions(of: date)
        guard let coarsest = positions.firstIndex(where: { $0 != nil }) else {
            preconditionFailure("a checked date names a unit")
        }
        
        let known = positions.compactMap { $0 }
        let finest = coarsest + known.count - 1
        let length = frame.grid.length(finest, at: known[known.count - 1])
        var window = PartWindow(unit: .chain(level: finest), from: 0, to: length, closing: nil)
        if let part, part.calendar == nil {
            window = partWindow(part.parts, in: frame.grid, unit: .chain(level: finest), length: length)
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
    ) -> PointWindow {
        let frame = frame(offset.least.calendar)
        let measure = SpanMeasure(offset.least, in: frame.grid, isOrdinal: isOrdinal)
        let granularity = Granularity(grid: frame.grid, unit: measure.unit)
        let placed = granules(
            placing: offset,
            direction,
            after: anchor,
            isOrdinal: isOrdinal,
            in: granularity,
            origin: frame.origin
        )
        guard offset.isSingle else {
            return rangeWindow(
                from: placed.first,
                to: placed.last,
                definitions: placed.definitions,
                in: granularity,
                part: part,
                frame: frame,
                for: point
            )
        }
        
        return window(
            in: placed.first,
            of: granularity,
            part: part,
            origin: frame.origin,
            definitions: placed.definitions
        )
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
    ) -> (first: HeldGranule, last: HeldGranule, definitions: [TimeAtom]) {
        let measure = SpanMeasure(offset.least, in: granularity.grid, isOrdinal: isOrdinal)
        let held = holding(node(of: anchor), in: granularity, origin: origin)
        let target = placed(after: held.start, measure, in: granularity, direction, origin: origin)
        guard !offset.isSingle else { return (target, target, held.atoms + target.atoms) }
        
        let mostMeasure = SpanMeasure(offset.most, in: granularity.grid, isOrdinal: isOrdinal)
        let far = placed(after: held.start, mostMeasure, in: granularity, direction, origin: origin)
        let isAfter = direction == .after
        
        return (isAfter ? target : far, isAfter ? far : target, held.atoms + target.atoms + far.atoms)
    }
    
    /// The window of the part list in `granule`, one of `granularity`, or the whole granule without one; for a part
    /// list of another calendar, the first of its windows that starts at or after the granule's start.
    private func window(
        in granule: HeldGranule,
        of granularity: Granularity,
        part: PartList?,
        origin: Int,
        definitions: [TimeAtom]
    ) -> PointWindow {
        if let part, part.calendar != nil {
            return crossWindow(part, after: granule.start).adding(definitions).window
        }
        
        guard let part else {
            return PointWindow(
                definitions: definitions,
                lower: WindowEdge(node: granule.start, offset: 0, isInclusive: true),
                upper: WindowEdge(node: granule.end, offset: 0, isInclusive: false)
            )
        }
        
        let grid = granularity.grid
        let window = partWindow(part.parts, in: grid, unit: granularity.unit, length: nil)
        let laid = laid(window.unit, in: granule, of: granularity, origin: origin)
        let ending = ending(window, of: laid, in: grid, origin: origin)
        
        return PointWindow(
            definitions: definitions + laid.atoms + ending.atoms,
            lower: WindowEdge(node: laid.start, offset: grid.instant(window.from), isInclusive: true),
            upper: WindowEdge(node: ending.node, offset: grid.instant(window.to), isInclusive: false)
        )
    }
    
    /// The granules from `first` to `last`, both included, or the window of the part list in one of them, a union
    /// (`rangeUnion(from:to:definitions:in:part:frame:)`).
    private func rangeWindow(
        from first: HeldGranule,
        to last: HeldGranule,
        definitions: [TimeAtom],
        in granularity: Granularity,
        part: PartList?,
        frame: CalendarFrame,
        for point: Int
    ) -> PointWindow {
        guard let part else {
            return PointWindow(
                definitions: definitions,
                lower: WindowEdge(node: first.start, offset: 0, isInclusive: true),
                upper: WindowEdge(node: last.end, offset: 0, isInclusive: false)
            )
        }
        
        let union = rangeUnion(
            from: first,
            to: last,
            definitions: definitions,
            in: granularity,
            part: part,
            frame: frame
        )
        
        return window(of: union, for: point)
    }
    
    /// The windows of the part list in the granules from `first` to `last`, both included. One that runs into the
    /// next granule reaches no further, and one of another calendar no further than `crossReach` reaches.
    private func rangeUnion(
        from first: HeldGranule,
        to last: HeldGranule,
        definitions: [TimeAtom],
        in granularity: Granularity,
        part: PartList,
        frame: CalendarFrame
    ) -> WindowUnion {
        guard part.calendar == nil else {
            let shortest = granularity.lengths().lowerBound
            
            return WindowUnion(
                definitions: definitions,
                granularity: granularity,
                frame: frame,
                count: granuleCount(reaching: crossReach(part), shortest: shortest),
                range: (first: first.start, last: last.start),
                edges: .cross(part, offset: 0)
            )
        }
        
        let window = partWindow(part.parts, in: granularity.grid, unit: granularity.unit, length: nil)
        let ends = [first, last].map { laid(window.unit, in: $0, of: granularity, origin: frame.origin) }
        
        return union(
            of: window,
            in: frame,
            definitions: definitions + ends.flatMap(\.atoms),
            range: (first: ends[0].start, last: ends[1].start)
        )
    }
    
    /// The window of the part list in any granule of its unit. One that runs into the next granule reaches no further.
    private func partUnion(_ list: PartList) -> WindowUnion {
        let frame = frame(list.calendar)
        let window = partWindow(list.parts, in: frame.grid, unit: gridUnit(of: list, in: frame.grid), length: nil)
        
        return union(of: window, in: frame, definitions: [], range: nil)
    }
    
    /// The window in each granule of its unit, or in those `range` holds. One that runs into the next granule reaches
    /// no further.
    private func union(
        of window: PartWindow,
        in frame: CalendarFrame,
        definitions: [TimeAtom],
        range: (first: Int, last: Int)?
    ) -> WindowUnion {
        let granularity = Granularity(grid: frame.grid, unit: window.unit)
        let to = frame.grid.instant(window.to)
        let isRunningOn = to > (window.closing == nil ? granularity.lengths().lowerBound : 0)
        
        return WindowUnion(
            definitions: definitions,
            granularity: granularity,
            frame: frame,
            count: isRunningOn ? 2 : 1,
            range: range,
            edges: .part(
                from: frame.grid.instant(window.from),
                to: to,
                closing: window.closing
            )
        )
    }
    
    /// The granule of `unit` that starts in `granule`, one of `granularity`, with the atoms it adds: itself, or, where
    /// `unit` is its cycle moved on, the one whose start lies in it, as one does.
    private func laid(
        _ unit: GridUnit,
        in granule: HeldGranule,
        of granularity: Granularity,
        origin: Int
    ) -> HeldGranule {
        guard unit != granularity.unit else {
            return HeldGranule(start: granule.start, end: granule.end, atoms: [])
        }
        
        let moved = Granularity(grid: granularity.grid, unit: unit)
        let start = table.makeNode()
        let laid = following(start, in: moved, origin: origin)
        let atoms = laid.atoms + [
            .alignment(node: start, origin: origin, moved),
            .difference(from: start, to: granule.start, most: Bound(0)),
            .difference(from: granule.end, to: start, most: Bound(0, isStrict: true))
        ]
        
        return HeldGranule(start: start, end: laid.end, atoms: atoms)
    }
    
    /// The node `window`'s `to` lies after in `granule`, one of its unit, and the atoms that place it.
    private func ending(
        _ window: PartWindow,
        of granule: HeldGranule,
        in grid: CalendarGrid,
        origin: Int
    ) -> (node: Int, atoms: [TimeAtom]) {
        guard let closing = window.closing else { return (node: granule.start, atoms: []) }
        
        return ending(at: closing, of: granule, ofUnit: window.unit, in: grid, origin: origin)
    }
    
    /// The first start of `closing` after `granule`'s, a granule of `unit`, and the atoms that place it: its end where
    /// the two are one unit, and otherwise a node of its own, as a unit moved on starts once in each granule of `unit`.
    private func ending(
        at closing: GridUnit,
        of granule: HeldGranule,
        ofUnit unit: GridUnit,
        in grid: CalendarGrid,
        origin: Int
    ) -> (node: Int, atoms: [TimeAtom]) {
        guard closing != unit else { return (node: granule.end, atoms: []) }
        
        let node = table.makeNode()
        let atoms: [TimeAtom] = [
            .alignment(node: node, origin: origin, Granularity(grid: grid, unit: closing)),
            .difference(from: node, to: granule.start, most: Bound(0, isStrict: true)),
            .difference(from: granule.end, to: node, most: Bound(0))
        ]
        
        return (node: node, atoms: atoms)
    }
    
    /// The first window of a part list of another calendar that starts at or after `formStart`.
    private func crossWindow(_ list: PartList, after formStart: Int) -> WindowMember {
        let frame = frame(list.calendar)
        let window = partWindow(list.parts, in: frame.grid, unit: gridUnit(of: list, in: frame.grid), length: nil)
        let granularity = Granularity(grid: frame.grid, unit: window.unit)
        let from = frame.grid.instant(window.from)
        let earlier = table.makeNode()
        let previous = following(earlier, in: granularity, origin: frame.origin)
        let granule = following(previous.end, in: granularity, origin: frame.origin)
        let ending = ending(window, of: granule, in: frame.grid, origin: frame.origin)
        let atoms = previous.atoms + granule.atoms + ending.atoms + [
            .alignment(node: earlier, origin: frame.origin, granularity),
            .difference(from: formStart, to: earlier, most: Bound(-from, isStrict: true)),
            .difference(from: previous.end, to: formStart, most: Bound(from))
        ]
        
        return WindowMember(
            definitions: atoms,
            lower: (node: previous.end, offset: from),
            upper: WindowEdge(node: ending.node, offset: frame.grid.instant(window.to), isInclusive: false)
        )
    }
    
    /// A bound on how far past `formStart` the window `crossWindow` places ends, in reference granules: the granule
    /// of the list's unit it is taken in starts less than the longest such granule, less the window's `from`, after
    /// `formStart`.
    private func crossReach(_ list: PartList) -> BigInteger {
        let frame = frame(list.calendar)
        let window = partWindow(list.parts, in: frame.grid, unit: gridUnit(of: list, in: frame.grid), length: nil)
        let longest = Granularity(grid: frame.grid, unit: window.unit).lengths().upperBound
        let end = frame.grid.instant(window.to) + (window.closing == nil ? 0 : longest)
        
        return longest - frame.grid.instant(window.from) + end
    }
    
    /// The granule a full date names, as a node pinned to its start; `nil` for a partial date or a date of a unit
    /// before `unit`.
    private func dateGranule(
        _ date: CalendarDate,
        part: PartList?,
        calendar: String,
        atOrAfter unit: GridUnit
    ) -> FormGranule? {
        let frame = frame(calendar)
        let positions = frame.grid.positions(of: date)
        guard positions.firstIndex(where: { $0 != nil }) == 0 else { return nil }
        
        let known = positions.compactMap { $0 }
        let dateUnit = GridUnit.chain(level: known.count - 1)
        guard dateUnit.isAtOrAfter(unit) else { return nil }
        
        var base = frame.origin
        var definitions: [TimeAtom] = []
        if let held = eraGranule(of: date, calendar: calendar, in: frame) {
            definitions = held.atoms
            base = held.start
        }
        let start = table.makeNode()
        definitions += pin(start, frame.grid.instant(frame.grid.start(of: known)), after: base)
        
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
    ) -> FormGranule? {
        let frame = frame(calendar)
        let measure = SpanMeasure(offset.least, in: frame.grid, isOrdinal: isOrdinal)
        guard measure.unit.isAtOrAfter(unit) else { return nil }
        
        let granularity = Granularity(grid: frame.grid, unit: measure.unit)
        let placed = granules(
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
    ) -> HeldGranule? {
        guard case let .string(era) = date.object["era"], let calendar else { return nil }
        
        let eraStart = table.node(.calendar(calendar, era: era))
        let first = Granularity(grid: frame.grid, unit: .chain(level: 0))
        
        return holding(eraStart, in: first, origin: frame.origin)
    }
    
    /// Holds `node` to `instant` after `base`.
    private func pin(_ node: Int, _ instant: BigInteger, after base: Int) -> [TimeAtom] {
        [
            .difference(from: base, to: node, most: Bound(instant)),
            .difference(from: node, to: base, most: Bound(-instant))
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
    private func window(of union: WindowUnion, for point: Int) -> PointWindow {
        let walk = walk(union, around: point)
        guard union.count > 1 else {
            let held = walk.granules[0]
            let member = member(of: union, at: held.start, end: held.end)
            
            return member.adding(union.definitions + walk.atoms).window
        }
        
        let start = table.makeNode()
        let any = following(start, in: union.granularity, origin: union.frame.origin)
        let inside = [.alignment(node: start, origin: union.frame.origin, union.granularity)] + any.atoms
            + (member(of: union, at: any.start, end: any.end)).window.membership(of: point)
        var members: [PointWindow] = []
        for granule in walk.granules {
            members.append(member(of: union, at: granule.start, end: granule.end).window)
        }
        
        return PointWindow(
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
    ) -> (granules: [HeldGranule], atoms: [TimeAtom]) {
        let granularity = union.granularity
        var granule = holding(node, in: granularity, origin: union.frame.origin)
        var granules = [granule]
        var atoms = granule.atoms
        var walked: BigInteger = 1
        while walked < union.count {
            granule = preceding(granule, in: granularity, origin: union.frame.origin)
            granules.append(granule)
            atoms += granule.atoms
            walked += 1
        }
        
        return (granules: granules, atoms: atoms)
    }
    
    /// The window of `union` in its admitted granule starting at `start` and ending at `end`, a new node where `nil`,
    /// admitted where `union`'s `range` admits the granule.
    private func member(of union: WindowUnion, at start: Int, end: Int?) -> WindowMember {
        var member: WindowMember
        switch union.edges {
        case let .part(from, to, closing):
            guard let closing else {
                member = WindowMember(
                    definitions: [],
                    lower: (node: start, offset: from),
                    upper: WindowEdge(node: start, offset: to, isInclusive: false)
                )
                break
            }
            
            let origin = union.frame.origin
            let granule = end.map { HeldGranule(start: start, end: $0, atoms: []) }
                ?? following(start, in: union.granularity, origin: origin)
            let ending = ending(
                at: closing,
                of: granule,
                ofUnit: union.granularity.unit,
                in: union.granularity.grid,
                origin: origin
            )
            member = WindowMember(
                definitions: granule.atoms + ending.atoms,
                lower: (node: start, offset: from),
                upper: WindowEdge(node: ending.node, offset: to, isInclusive: false)
            )
            
        case let .cross(list, offset):
            guard offset != 0 else {
                member = crossWindow(list, after: start)
                break
            }
            
            let base = table.makeNode()
            member = crossWindow(list, after: base).adding(pin(base, offset, after: start))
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
    private func start(of member: WindowMember) -> (start: WindowChain.Start, atoms: [TimeAtom]) {
        var node = member.lower.node
        var atoms: [TimeAtom] = []
        if member.lower.offset != 0 {
            node = table.makeNode()
            atoms = pin(node, member.lower.offset, after: member.lower.node)
        }
        
        return (start: (node: node, conditions: member.conditions, exclusions: member.exclusions), atoms: atoms)
    }
    
    /// `union` at instants past the start of its calendar's root (`CalendarFrame.root`), and the roots of the
    /// calendars it reads: one, or two where its part list's calendar has another.
    private func periodic(_ union: WindowUnion) -> (union: PeriodicUnion, roots: [String]) {
        let root = union.frame.root
        switch union.edges {
        case let .part(from, to, closing):
            let grid = union.granularity.grid
            
            return (
                union: PeriodicUnion(
                    granularity: union.granularity,
                    start: root.offset,
                    count: union.count,
                    edges: .part(from: from, to: to, closing: closing.map { Granularity(grid: grid, unit: $0) })
                ),
                roots: [root.calendar]
            )
            
        case let .cross(list, offset):
            let frame = frame(list.calendar)
            let window = partWindow(list.parts, in: frame.grid, unit: gridUnit(of: list, in: frame.grid), length: nil)
            let edges = PeriodicUnion.Edges.cross(
                offset: offset,
                granularity: Granularity(grid: frame.grid, unit: window.unit),
                start: frame.root.offset,
                from: frame.grid.instant(window.from),
                to: frame.grid.instant(window.to),
                closing: window.closing.map { Granularity(grid: frame.grid, unit: $0) }
            )
            
            return (
                union: PeriodicUnion(
                    granularity: union.granularity,
                    start: root.offset,
                    count: union.count,
                    edges: edges
                ),
                roots: [root.calendar, frame.root.calendar]
            )
        }
    }
    
    /// The instants both `first` and `second` hold, each windows disjoint and in order, as such windows, those that
    /// meet merged into one.
    private static func intersecting(
        _ first: [(start: BigInteger, end: BigInteger)],
        _ second: [(start: BigInteger, end: BigInteger)]
    ) -> [(start: BigInteger, end: BigInteger)] {
        var shared: [(start: BigInteger, end: BigInteger)] = []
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
    private func granuleCount(reaching reach: BigInteger, shortest: BigInteger) -> BigInteger {
        max(1, (reach - 1) / shortest + 1)
    }
    
    /// The granule of `granularity` holding `point`.
    private func holding(_ point: Int, in granularity: Granularity, origin: Int) -> HeldGranule {
        let start = table.makeNode()
        let granule = following(start, in: granularity, origin: origin)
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
    ) -> HeldGranule {
        let start = table.makeNode()
        let atoms: [TimeAtom] = [
            .alignment(node: start, origin: origin, granularity),
            .step(from: start, to: granule.start, origin: origin, .next(granularity))
        ] + (spacing(from: start, to: granule.start, in: granularity))
        
        return HeldGranule(start: start, end: granule.start, atoms: atoms)
    }
    
    /// The granule starting at `start`, which is a start of `granularity`: a new node for its end, the next start.
    private func following(_ start: Int, in granularity: Granularity, origin: Int) -> HeldGranule {
        let end = table.makeNode()
        let atoms: [TimeAtom] = [
            .alignment(node: end, origin: origin, granularity),
            .step(from: start, to: end, origin: origin, .next(granularity))
        ] + (spacing(from: start, to: end, in: granularity))
        
        return HeldGranule(start: start, end: end, atoms: atoms)
    }
    
    /// How far apart two starts of `granularity` lie, one the next after the other.
    private func spacing(from start: Int, to end: Int, in granularity: Granularity) -> [TimeAtom] {
        let spacing = granularity.spacing()
        
        return [
            .difference(from: start, to: end, most: Bound(spacing.upperBound)),
            .difference(from: end, to: start, most: Bound(-spacing.lowerBound))
        ]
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
    ) -> HeldGranule {
        let grid = granularity.grid
        var least: BigInteger = 0
        var most: BigInteger = 0
        for key in measure.keys {
            let lengths = grid.lengths[key.level]
            let isPreserved = stride(from: key.level + 1, through: granularity.unit.level, by: 1).allSatisfy { level in
                if case .constant = grid.calendar.units[level].per {
                    return true
                }
                
                return false
            }
            let shortest = grid.instant(lengths.min() ?? 1)
            let longest = grid.instant(lengths.max() ?? 1)
            if key.level == granularity.unit.level || isPreserved && grid.isAlike(key.level) {
                least += shortest * key.count
                most += longest * key.count
            } else {
                least += shortest * max(key.count - 1, 0)
                most += longest * (key.count + 1)
            }
        }
        
        let target = table.makeNode()
        let granule = following(target, in: granularity, origin: origin)
        let step = step(placing: measure.keys, in: granularity, direction)
        let isAfter = direction == .after
        let atoms = granule.atoms + [
            .alignment(node: target, origin: origin, granularity),
            step.map { .step(from: start, to: target, origin: origin, $0) } ?? .unknown,
            .difference(from: start, to: target, most: Bound(isAfter ? most : -least)),
            .difference(from: target, to: start, most: Bound(isAfter ? -least : most))
        ]
        
        return HeldGranule(start: target, end: granule.end, atoms: atoms)
    }
    
    /// The placement of `keys` from the starts of `granularity`. A number past its parent's last goes back to that
    /// last, so where a finer number is kept under it, the granule placed moves back as the start moves on: it is then
    /// given in pieces, one for each class of the granules of the deepest unit where that may be
    /// (`SpanPlacement.classes(at:)`); `nil` where they are not read within the limits.
    private func step(
        placing keys: [SpanKey],
        in granularity: Granularity,
        _ direction: TimeDirection
    ) -> GranuleStep? {
        let grid = granularity.grid
        guard
            let first = keys.first(where: { $0.count != 0 }),
            let level = grid.varyingLevel(after: first.level, before: granularity.unit.level)
        else {
            return .placement(granularity, keys: keys, direction: direction)
        }
        
        let coarse = SpanPlacement(grid: grid, keys: keys.filter { $0.level <= level }, direction: direction)
        guard let classes = coarse.classes(at: level) else { return nil }
        guard classes.count > 1 else { return .placement(granularity, keys: keys, direction: direction) }
        
        return .pieces(classes.map { runs in
            .placement(
                Granularity(grid: grid, unit: granularity.unit, runs: runs),
                keys: keys,
                direction: direction
            )
        })
    }
    
    /// The window of a part list in a granule of `unit`, `length` long where known: each part but the last narrows
    /// to one granule of its sub-unit, and the last runs from the start of its `from` to the end of its `to`, in the
    /// next granule where `to` is less than `from`. A part of a cycle over granules of different lengths begins with
    /// the cycle moved on to the part's first of them and ends with the one moved on past its last.
    private func partWindow(
        _ names: [CodePointString],
        in grid: CalendarGrid,
        unit: GridUnit,
        length: BigInteger?
    ) -> PartWindow {
        var unit = unit
        var closing: GridUnit?
        var start: BigInteger = 0
        var level = unit.level
        var isCycle = unit != .chain(level: unit.level)
        var length = length
        if length == nil, grid.isAlike(level) {
            length = grid.lengths[level][0] * unit.stride
        }
        for (index, name) in names.enumerated() {
            guard let part = grid.calendar.part(named: name.text) else {
                preconditionFailure("\(name.text) names no part of the calendar")
            }
            
            let isLast = index == names.count - 1
            if isCycle, !grid.isAlike(level) {
                closing = unit.moved(by: BigInteger(part.to))
                unit = unit.moved(by: BigInteger(part.from - 1))
                guard !isLast else {
                    return PartWindow(unit: unit, from: 0, to: 0, closing: closing)
                }
                
                isCycle = false
                continue
            }
            
            let subLevel = isCycle ? level : level + 1
            let base = isCycle ? 1 : grid.calendar.units[subLevel].first
            let from = grid.offset(before: BigInteger(part.from - base), level: subLevel)
            guard isLast else {
                start += from
                length = grid.length(subLevel, at: BigInteger(part.from - base))
                level = subLevel
                isCycle = false
                continue
            }
            
            let to = grid.offset(before: BigInteger(part.to - base + 1), level: subLevel)
            guard part.to < part.from else {
                return PartWindow(unit: unit, from: start + from, to: start + to, closing: nil)
            }
            guard let length else {
                return PartWindow(unit: unit, from: from, to: to, closing: closing ?? unit)
            }
            
            return PartWindow(unit: unit, from: start + from, to: start + length + to, closing: nil)
        }
        
        preconditionFailure("a part list names a part")
    }
    
    private func gridUnit(of list: PartList, in grid: CalendarGrid) -> GridUnit {
        guard let first = list.parts.first, let part = grid.calendar.part(named: first.text) else {
            preconditionFailure("a part list names a part of its calendar")
        }
        
        return grid.unit(named: part.of)
    }
    
    /// The calendar `id` names, the reference calendar where `nil`. The shape phase holds every calendar value to a
    /// calendar of the world.
    private func frame(_ id: String?) -> CalendarFrame {
        guard let id = id ?? reference, let frame = frames[id] else {
            preconditionFailure("a calendar value names no calendar of the world")
        }
        
        return frame
    }
}
