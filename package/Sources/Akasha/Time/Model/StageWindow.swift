//
//  StageWindow.swift
//  Akasha
//

/// The instants of a time: from the latest of `lowers` to the earliest of `uppers`, a bound itself allowed where
/// `isInclusive`, in one of `unions` where given, none where they are none, and in `part` where given, read in the
/// personal time of a stage whose origin is `origin`. `definitions`, which hold in every placement, place the
/// nodes the bounds lean on. A predicate asks whether an instant lies in a set at a first instant of it there: a bound
/// of the set, of it or of a stretch, or a window start near one (`TimeFormReader.chain(of:around:)`).
struct StageWindow {
    // MARK: - Property
    typealias Edge = InstantSet.Edge
    
    let definitions: [TimeAtom]
    let lowers: [Edge]
    let uppers: [Edge]
    let origin: Int
    let unions: [WindowUnion]?
    let part: InstantSet?
    /// Whether its instants are ones a stage holds, read over the stage's course (`within(_:)`); otherwise its personal
    /// time runs with world time from `origin` alone, as out of world time.
    let isInStage: Bool
    
    /// Whether it is one interval, read by its bounds alone; otherwise it is read at its first instants.
    var isInterval: Bool {
        unions == nil && part == nil
    }
    /// Where an upper bound lies before a lower one, so that it holds no instant.
    var crossing: TimeConstraint {
        TimeConstraint(alternatives: lowers.flatMap { lower in
            uppers.map { upper -> [TimeAtom] in
                let isStrict = lower.isInclusive && upper.isInclusive
                
                return [.difference(from: lower.node, to: upper.node, most: Bound(0, isStrict: isStrict))]
            }
        })
    }
    /// Whether it has no first instant past which all of it lies: it has no lower bound, nor unions that each start.
    private var isBoundless: Bool {
        lowers.isEmpty && unions?.allSatisfy(\.isBoundedBelow) != true
    }
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom],
        lowers: [Edge],
        uppers: [Edge],
        origin: Int = 0,
        unions: [WindowUnion]? = nil,
        part: InstantSet? = nil,
        isInStage: Bool = false
    ) {
        self.definitions = definitions
        self.lowers = lowers
        self.uppers = uppers
        self.origin = origin
        self.unions = unions
        self.part = part
        self.isInStage = isInStage
    }
    
    // MARK: - Public
    /// The instants of it that the stage of `frame` holds, read in that stage's personal time.
    func within(_ frame: StageFrame) -> StageWindow {
        let bounded = bounded(by: frame)
        
        return StageWindow(
            definitions: definitions,
            lowers: bounded.lowers,
            uppers: bounded.uppers,
            origin: frame.origin,
            unions: unions,
            part: part,
            isInStage: true
        )
    }
    
    /// Its instants after each of `lowers` and before each of `uppers` as well, read in the personal time of `origin`.
    func narrowed(after lowers: [Edge], before uppers: [Edge], from origin: Int) -> StageWindow {
        StageWindow(
            definitions: definitions,
            lowers: self.lowers + lowers,
            uppers: self.uppers + uppers,
            origin: origin,
            unions: unions,
            part: part,
            isInStage: isInStage
        )
    }
    
    /// Its instants that lie in `set` as well, read in the personal time of `origin`.
    func narrowed(into set: InstantSet, from origin: Int) -> StageWindow {
        StageWindow(
            definitions: definitions,
            lowers: lowers,
            uppers: uppers,
            origin: origin,
            unions: unions,
            part: part.map { .all([$0, set]) } ?? set,
            isInStage: isInStage
        )
    }
    
    /// Where it holds no instant: of an interval, where its bounds cross.
    func emptiness(reader: TimeFormReader) -> DefinitionalForm {
        isInterval ? DefinitionalForm(crossing) : missing(.every, reader: reader)
    }
    
    /// Where the stage of `frame` holds an instant of it.
    func meeting(_ frame: StageFrame, reader: TimeFormReader) -> DefinitionalForm {
        guard isInterval else { return bounded(by: frame).meeting(.every, reader: reader) }
        
        return DefinitionalForm(bounded(by: frame).emptiness(reader: reader).constraint.negation())
    }
    
    /// Where an instant of it lies in `set`. The instants it shares with the set begin at a lower bound of it or of the
    /// set, or just past one not allowed, or reach back without end, so it holds where one of those first instants lies
    /// in both: one alternative for each lower bound.
    func meeting(_ set: InstantSet, reader: TimeFormReader) -> DefinitionalForm {
        guard isInterval else {
            return meeting(firsts: set.lowers, back: set.holds(nil), reader: reader, inside: set.holds)
        }
        
        var alternatives: [TimeFormula] = []
        if lowers.isEmpty {
            alternatives.append(set.holds(nil))
        }
        var seen = Set<[Int]>()
        let firsts = (lowers + set.lowers).filter { first in
            seen.insert([first.node, first.isInclusive ? 1 : 0]).inserted
        }
        for first in firsts {
            let inside = TimeConstraint(Self.lying(first, after: lowers, before: uppers)).formula
            alternatives.append(.all([inside, set.holds(first)]))
        }
        
        return DefinitionalForm(TimeConstraint(formula: .any(alternatives)))
    }
    
    /// Where no instant of it lies in `set`: none of the first instants it may share with the set does
    /// (`meeting(_:reader:)`).
    func missing(_ set: InstantSet, reader: TimeFormReader) -> DefinitionalForm {
        missing(firsts: set.lowers, back: set.misses(nil), reader: reader, outside: set.misses)
    }
    
    /// Where every instant's personal time is less than `point`'s, or at most it where not `isStrict`. `nil` lies
    /// before every instant.
    func precedes(_ point: PersonalPoint?, isStrict: Bool, reader: TimeFormReader) -> DefinitionalForm {
        guard let point else { return DefinitionalForm(.never) }
        
        guard isInterval else {
            let placed = reader.node(at: point, from: origin)
            let firsts = [(node: placed.node, isInclusive: isStrict)]
            let missed = missing(firsts: firsts, back: .always, reader: reader) { first in
                let most = Bound(0, isStrict: isStrict || !first.isInclusive)
                
                return .atom(.difference(from: placed.node, to: first.node, most: most))
            }
            
            return Self.placing(missed, by: placed.definition, where: point.condition)
        }
        
        return DefinitionalForm(uppers.reduce(.never) { result, upper in
            result.or(PersonalPoint(node: upper.node, origin: origin).isAtMost(
                point,
                isStrict: isStrict && upper.isInclusive
            ))
        })
    }
    
    /// Where `point`'s personal time is less than every instant's, or at most it where not `isStrict`. `nil` lies
    /// before every instant.
    func follows(_ point: PersonalPoint?, isStrict: Bool, reader: TimeFormReader) -> DefinitionalForm {
        guard let point else { return DefinitionalForm(.always) }
        
        guard isInterval else {
            let placed = reader.node(at: point, from: origin)
            let missed = missing(firsts: [], back: .never, reader: reader) { first in
                let most = Bound(0, isStrict: isStrict && first.isInclusive)
                
                return .atom(.difference(from: first.node, to: placed.node, most: most))
            }
            
            return Self.placing(missed, by: placed.definition, where: point.condition)
        }
        
        return DefinitionalForm(lowers.reduce(.never) { result, lower in
            result.or(point.isAtMost(
                PersonalPoint(node: lower.node, origin: origin),
                isStrict: isStrict && lower.isInclusive
            ))
        })
    }
    
    /// Where no instant lies in `interval`, in world time.
    func misses(_ interval: StayInterval, reader: TimeFormReader) -> DefinitionalForm {
        guard isInterval else {
            let from = interval.from
            let firsts = from.map { [(node: $0, isInclusive: true)] } ?? []
            
            return missing(firsts: firsts, back: from == nil ? .never : .always, reader: reader) { first in
                var outside: [TimeFormula] = []
                if let from {
                    outside.append(.atom(.difference(from: from, to: first.node, most: Bound(0, isStrict: true))))
                }
                if let ending = interval.ending {
                    let past = TimeAtom.difference(
                        from: first.node,
                        to: ending.node,
                        most: Bound(0, isStrict: first.isInclusive)
                    )
                    outside.append(.all((ending.atoms + [past]).map { .atom($0) }))
                }
                
                return .any(outside)
            }
        }
        
        var result = emptiness(reader: reader).constraint
        if let from = interval.from {
            result = result.or(precedes(PersonalPoint(node: from, origin: origin), isStrict: true, reader: reader)
                .constraint)
        }
        if let ending = interval.ending {
            let follows = follows(PersonalPoint(node: ending.node, origin: origin), isStrict: true, reader: reader)
            result = result.or(TimeConstraint(ending.atoms).and(follows.constraint))
        }
        
        return DefinitionalForm(result)
    }
    
    /// Where no instant's personal time lies in `stretch`.
    func misses(_ stretch: PersonalStretch, reader: TimeFormReader) -> DefinitionalForm {
        var result = emptiness(reader: reader).or(DefinitionalForm(stretch.start.absent))
        for (index, start) in stretch.start.readings.enumerated() {
            if !isInterval {
                let ends = stretch.ends(from: index)
                result = result.or(missing(from: start, endingAt: ends, of: stretch, reader: reader))
                continue
            }
            
            result = result.or(precedes(start, isStrict: true, reader: reader))
            for end in stretch.ends(from: index) {
                let reached = follows(end.reading, isStrict: false, reader: reader).constraint
                // An end at the start leaves nothing.
                let ended = PersonalPoint.compare(end.reading, start).or(reached)
                let ending = stretch.isEndedEarlier ? ended : PersonalPoint.compare(start, end.reading).and(ended)
                result = result.or(DefinitionalForm(end.given.and(ending)))
            }
        }
        
        return result
    }
    
    // MARK: - Private
    /// Where the instant at `first`'s node, or the instants just past it where it is not `isInclusive`, lie after each
    /// of `lowers` and before each of `uppers`, each bound itself allowed where `isInclusive`.
    private static func lying(_ first: Edge, after lowers: [Edge], before uppers: [Edge]) -> [TimeAtom] {
        let after = lowers.map { lower in
            TimeAtom.difference(
                from: first.node,
                to: lower.node,
                most: Bound(0, isStrict: first.isInclusive && !lower.isInclusive)
            )
        }
        let before = uppers.map { upper in
            TimeAtom.difference(
                from: upper.node,
                to: first.node,
                most: Bound(0, isStrict: !first.isInclusive || !upper.isInclusive)
            )
        }
        
        return after + before
    }
    
    /// The same instants and reading, bounded by the stage of `frame` as well.
    private func bounded(by frame: StageFrame) -> StageWindow {
        StageWindow(
            definitions: definitions,
            lowers: lowers + (frame.start.map { [(node: $0, isInclusive: true)] } ?? []),
            uppers: uppers + (frame.stop.map { [(node: $0, isInclusive: true)] } ?? []),
            origin: origin,
            unions: unions,
            part: part,
            isInStage: isInStage
        )
    }
    
    /// Where an instant of it lies in a set that `inside` holds an instant in, where the instant at an edge, or just
    /// past it, lies in the set: one of the first instants of it in the set (`candidates(from:reader:)`) does, or,
    /// where it reaches back without end, the set does as well, `back`.
    private func meeting(
        firsts: [Edge],
        back: TimeFormula,
        reader: TimeFormReader,
        inside: (Edge) -> TimeFormula
    ) -> DefinitionalForm {
        var alternatives = candidates(from: firsts, reader: reader).map { group in
            TimeFormula.all(group.placed + [.any(group.candidates.map { candidate in
                .all([within(candidate.first), candidate.inside, inside(candidate.first)])
            })])
        }
        if isBoundless {
            alternatives.append(.all([part?.holds(nil) ?? .always, back]))
        }
        
        return DefinitionalForm(TimeConstraint(formula: .any(alternatives)))
    }
    
    /// Where no instant of it lies in a set, `outside` where the instant at an edge, or just past it, does not: none of
    /// the first instants of it the set may hold (`candidates(from:reader:)`) lies in both, and, where it reaches back
    /// without end, the set does not, `back`.
    private func missing(
        firsts: [Edge],
        back: TimeFormula,
        reader: TimeFormReader,
        outside: (Edge) -> TimeFormula
    ) -> DefinitionalForm {
        var conjuncts = candidates(from: firsts, reader: reader).map { group in
            let missed = TimeFormula.all(group.placed + group.candidates.map { candidate in
                .any([within(candidate.first).negation(), candidate.outside, outside(candidate.first)])
            })
            
            return group.placed.isEmpty ? missed : .any([group.bound.map { within($0).negation() } ?? .never, missed])
        }
        if isBoundless {
            conjuncts.append(.any([part?.misses(nil) ?? .never, back]))
        }
        
        let missed = TimeFormula.all(conjuncts)
        
        // Its bounds alone settle it where they cross, before any of the rest is read.
        return DefinitionalForm(TimeConstraint(formula: isInterval ? missed : .any([crossing.formula, missed])))
    }
    
    /// Where the instant at `edge`, or just past it, lies between its bounds.
    private func within(_ edge: Edge) -> TimeFormula {
        TimeConstraint(Self.lying(edge, after: lowers, before: uppers)).formula
    }
    
    /// Where no instant of it lies in `stretch` as `misses(_:reader:)` reads it, where its start is read as `start`:
    /// the set from `start`'s personal time, or reaching back where it is `nil`, that holds no instant at or past an
    /// end given there.
    private func missing(
        from start: PersonalPoint?,
        endingAt ends: [(reading: PersonalPoint?, given: TimeConstraint)],
        of stretch: PersonalStretch,
        reader: TimeFormReader
    ) -> DefinitionalForm {
        let placed = start.map { reader.node(at: $0, from: origin) }
        let firsts = placed.map { [(node: $0.node, isInclusive: true)] } ?? []
        let back: TimeFormula = start == nil ? .never : .always
        let missed = missing(firsts: firsts, back: back, reader: reader) { first in
            var outside: [TimeFormula] = []
            if let placed {
                outside.append(.atom(.difference(from: placed.node, to: first.node, most: Bound(0, isStrict: true))))
            }
            let instant = PersonalPoint(node: first.node, origin: origin)
            for end in ends {
                let reached = end.reading.map { $0.isAtMost(instant, isStrict: false) } ?? .always
                let ending = stretch.isEndedEarlier
                    ? PersonalPoint.compare(end.reading, start).or(reached)
                    : PersonalPoint.compare(start, end.reading).and(reached)
                outside.append(end.given.and(ending).formula)
            }
            
            return .any(outside)
        }
        
        return Self.placing(missed, by: placed?.definition ?? .always, where: start?.condition ?? .always)
    }
    
    /// The instants that may be the first of it in a set whose lower bounds are `firsts`, beside its own and its
    /// `part`'s, each with where it lies in its unions and its part and where not: each lower bound, with, for each
    /// union, the starts of the windows near it, and the start of each union's first window. A union's windows never
    /// start earlier as their granules move on, so its first instant at or past a bound is the bound or one of those
    /// starts. Those near a bound count where the bound lies in the window, as `placed` then places them.
    private func candidates(
        from firsts: [Edge],
        reader: TimeFormReader
    ) -> [(
        bound: Edge?,
        placed: [TimeFormula],
        candidates: [(first: Edge, inside: TimeFormula, outside: TimeFormula)]
    )] {
        typealias Candidate = (first: Edge, inside: TimeFormula, outside: TimeFormula)
        func starts(of chain: WindowChain) -> [Candidate] {
            chain.starts.map { start in
                (
                    first: (node: start.node, isInclusive: true),
                    inside: .all(start.conditions.map { .atom($0) }),
                    outside: TimeConstraint(alternatives: start.exclusions).formula
                )
            }
        }
        // Each in the part as well.
        func parted(_ candidates: [Candidate]) -> [Candidate] {
            guard let part else { return candidates }
            
            return candidates.map { candidate in
                (
                    first: candidate.first,
                    inside: .all([candidate.inside, part.holds(candidate.first)]),
                    outside: .any([candidate.outside, part.misses(candidate.first)])
                )
            }
        }
        var groups: [(bound: Edge?, placed: [TimeFormula], candidates: [Candidate])] = []
        var seen = Set<[Int]>()
        for first in lowers + firsts + (part?.lowers ?? [])
        where seen.insert([first.node, first.isInclusive ? 1 : 0]).inserted {
            guard let unions else {
                groups.append((
                    bound: first,
                    placed: [],
                    candidates: parted([(first: first, inside: .always, outside: .never)])
                ))
                continue
            }
            
            let near = reader.instant(of: first.node)
            let chains = unions.map { reader.chain(of: $0, around: near.node) }
            let windows = chains.flatMap(\.holding)
            let bound = Candidate(
                first: first,
                inside: .any(windows.map { TimeConstraint($0.membership(of: near.node)).formula }),
                outside: .all(windows.map { TimeConstraint(alternatives: $0.complement(of: near.node)).formula })
            )
            groups.append((
                bound: first,
                placed: [near.definition.formula] + chains.map { TimeConstraint($0.definitions).formula },
                candidates: parted([bound] + chains.flatMap(starts))
            ))
        }
        for union in unions ?? [] {
            guard let earliest = reader.earliest(of: union) else { continue }
            
            groups.append((
                bound: nil,
                placed: [TimeConstraint(earliest.definitions).formula],
                candidates: parted(starts(of: earliest))
            ))
        }
        
        return groups
    }
    
    /// `form` read of a point whose node `definition` places, where the point is read so, `condition`.
    private static func placing(
        _ form: DefinitionalForm,
        by definition: TimeConstraint,
        where condition: TimeFormula
    ) -> DefinitionalForm {
        DefinitionalForm(
            TimeConstraint(formula: .all([condition, form.constraint.formula])),
            definitions: (definition.isAlways ? [] : [definition]) + form.definitions
        )
    }
}
