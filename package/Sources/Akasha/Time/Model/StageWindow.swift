//
//  StageWindow.swift
//  Akasha
//

/// The instants of a time: from the latest of `lowers` to the earliest of `uppers`, a bound itself allowed where
/// `isInclusive`, in one of `unions` where given, none where they are none, and in a stretch of each of `groups`, read
/// in the personal time of a stage whose origin is `origin`. `definitions`, which hold in every placement, place the
/// nodes the bounds lean on. A predicate asks whether an instant lies in a set at a first instant of it there: a bound
/// of the set, of it or of a stretch, or a window start near one (`TimeFormReader.chain(of:around:)`).
struct StageWindow {
    // MARK: - Property
    /// A lower bound of a set: the instant at `node`, or the instants just past it where not `isInclusive`.
    typealias Edge = (node: Int, isInclusive: Bool)
    
    let definitions: [TimeAtom]
    let lowers: [Edge]
    let uppers: [Edge]
    let origin: Int
    let unions: [WindowUnion]?
    let groups: [[TimeStretch]]
    /// Whether its instants are ones a stage holds, read over the stage's course (`within(_:)`); otherwise its personal
    /// time runs with world time from `origin` alone, as out of world time.
    let isInStage: Bool
    
    /// Whether it is one interval, read by its bounds alone; otherwise it is read at its first instants.
    var isInterval: Bool {
        unions == nil && groups.isEmpty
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
        groups: [[TimeStretch]] = [],
        isInStage: Bool = false
    ) {
        self.definitions = definitions
        self.lowers = lowers
        self.uppers = uppers
        self.origin = origin
        self.unions = unions
        self.groups = groups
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
            groups: groups,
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
            groups: groups,
            isInStage: isInStage
        )
    }
    
    /// Its instants that lie in a stretch of each of `groups` as well, read in the personal time of `origin`.
    func narrowed(into groups: [[TimeStretch]], from origin: Int) -> StageWindow {
        StageWindow(
            definitions: definitions,
            lowers: lowers,
            uppers: uppers,
            origin: origin,
            unions: unions,
            groups: self.groups + groups,
            isInStage: isInStage
        )
    }
    
    /// Where it holds no instant: of an interval, an upper bound lies before a lower one.
    func emptiness(reader: TimeFormReader) -> DefinitionalForm {
        guard isInterval else {
            return missing(firsts: [], back: .always, reader: reader) { _ in .never }
        }
        
        return DefinitionalForm(TimeConstraint(alternatives: lowers.flatMap { lower in
            uppers.map { upper -> [TimeAtom] in
                let isStrict = lower.isInclusive && upper.isInclusive
                
                return [.difference(from: lower.node, to: upper.node, most: Bound(0, isStrict: isStrict))]
            }
        }))
    }
    
    /// Where the stage of `frame` holds an instant of it.
    func meeting(_ frame: StageFrame, reader: TimeFormReader) -> DefinitionalForm {
        guard isInterval else { return bounded(by: frame).meeting(stretches: [], reader: reader) }
        
        return DefinitionalForm(bounded(by: frame).emptiness(reader: reader).constraint.negation())
    }
    
    /// Where an instant of it lies in a stage of each of `groups` (`meeting(stretches:reader:)`).
    func meeting(each groups: [[StageFrame]], reader: TimeFormReader) -> DefinitionalForm {
        meeting(stretches: groups.map { $0.map(TimeStretch.init) }, reader: reader)
    }
    
    /// Where no instant of it lies in a stage of each of `groups` (`missing(stretches:reader:)`).
    func missing(each groups: [[StageFrame]], reader: TimeFormReader) -> DefinitionalForm {
        missing(stretches: groups.map { $0.map(TimeStretch.init) }, reader: reader)
    }
    
    /// Where an instant of it lies in a stretch of each of `groups`. The instants it shares with one stretch of each
    /// group begin at a lower bound of it or of a stretch, or just past one not allowed, or reach back without end, so
    /// it holds where one of those first instants lies in it and in a stretch of each group: one alternative for each
    /// lower bound, so it grows with the stretches and not with the ways to pick one of each group.
    func meeting(stretches groups: [[TimeStretch]], reader: TimeFormReader) -> DefinitionalForm {
        guard isInterval else {
            let firsts = groups.flatMap { $0.compactMap(\.lower) }
            
            return meeting(firsts: firsts, back: Self.back(groups), reader: reader) { first in
                Self.lying(first, in: groups)
            }
        }
        
        var alternatives: [TimeFormula] = []
        if lowers.isEmpty {
            alternatives.append(Self.back(groups))
        }
        var seen = Set<[Int]>()
        let firsts = (lowers + groups.flatMap { $0.compactMap(\.lower) }).filter { first in
            seen.insert([first.node, first.isInclusive ? 1 : 0]).inserted
        }
        for first in firsts {
            let inside = TimeConstraint(Self.lying(first, after: lowers, before: uppers)).formula
            alternatives.append(.all([inside, Self.lying(first, in: groups)]))
        }
        
        return DefinitionalForm(TimeConstraint(formula: .any(alternatives)))
    }
    
    /// Where no instant of it lies in a stretch of each of `groups`: the negation of `meeting(stretches:reader:)`, and
    /// where it is not one interval, where none of the first instants it may share with them does.
    func missing(stretches groups: [[TimeStretch]], reader: TimeFormReader) -> DefinitionalForm {
        guard !isInterval else {
            return DefinitionalForm(meeting(stretches: groups, reader: reader).constraint.negation())
        }
        
        let firsts = groups.flatMap { $0.compactMap(\.lower) }
        
        return missing(firsts: firsts, back: Self.back(groups), reader: reader) { first in
            Self.lying(first, in: groups).negation()
        }
    }
    
    /// Where every instant's personal time is less than `point`'s, or at most it where not `isStrict`. `nil` lies
    /// before every instant.
    func precedes(_ point: PersonalPoint?, isStrict: Bool, reader: TimeFormReader) -> DefinitionalForm {
        guard let point else { return DefinitionalForm(.never) }
        
        guard isInterval else {
            let placed = reader.node(at: point, from: origin)
            let firsts = [(node: placed.node, isInclusive: isStrict)]
            let missed = missing(firsts: firsts, back: .never, reader: reader) { first in
                let most = Bound(0, isStrict: isStrict || !first.isInclusive)
                
                return .atom(.difference(from: placed.node, to: first.node, most: most))
            }
            
            return Self.placing(missed, at: placed.atoms, where: point.condition)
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
            let missed = missing(firsts: [], back: .always, reader: reader) { first in
                let most = Bound(0, isStrict: isStrict && first.isInclusive)
                
                return .atom(.difference(from: first.node, to: placed.node, most: most))
            }
            
            return Self.placing(missed, at: placed.atoms, where: point.condition)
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
            
            return missing(firsts: firsts, back: from == nil ? .always : .never, reader: reader) { first in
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
    
    /// Where no instant lies in the stretch from one of `starts`, the personal time at which something comes to hold,
    /// up to and not including the first of `ends` given at or after it, or where `absent` holds and there is no
    /// stretch. A start or end of `nil` lies before every instant. Where `isEndedEarlier`, an end given before the
    /// start leaves the stretch empty as well, as a change before the instant of coming to know does.
    func misses(
        from starts: [PersonalPoint?],
        absent: TimeConstraint,
        ends: [(reading: PersonalPoint?, given: TimeConstraint)],
        isEndedEarlier: Bool,
        reader: TimeFormReader
    ) -> DefinitionalForm {
        var result = emptiness(reader: reader).or(DefinitionalForm(absent))
        for start in starts {
            if !isInterval {
                let missed = missing(from: start, ends: ends, isEndedEarlier: isEndedEarlier, reader: reader)
                result = result.or(missed)
                continue
            }
            
            result = result.or(precedes(start, isStrict: true, reader: reader))
            for end in ends {
                let reached = follows(end.reading, isStrict: false, reader: reader).constraint
                let ending = isEndedEarlier
                    ? compare(end.reading, start).or(reached)
                    : compare(start, end.reading).and(reached)
                result = result.or(DefinitionalForm(end.given.and(ending)))
            }
        }
        
        return result
    }
    
    // MARK: - Private
    /// Where every group's stretches reach back without end and one of each holds: a set they bound reaches back.
    private static func back(_ groups: [[TimeStretch]]) -> TimeFormula {
        .all(groups.map { group in
            .any(group.filter { $0.lower == nil }.map(\.condition.formula))
        })
    }
    
    /// Where the instant at `first`, or just past it where not `isInclusive`, lies in a stretch of each of `groups`.
    private static func lying(_ first: Edge, in groups: [[TimeStretch]]) -> TimeFormula {
        .all(groups.map {
            .any($0.map { stretch in
                .all([stretch.condition.formula] + lying(
                    first,
                    after: stretch.lower.map { [$0] } ?? [],
                    before: stretch.upper.map { [$0] } ?? []
                ).map { .atom($0) })
            })
        })
    }
    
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
            groups: groups,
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
        guard let read = try? candidates(from: firsts, reader: reader) else { return DefinitionalForm(.unknown) }
        
        var alternatives = read.candidates.map { candidate in
            TimeFormula.all(
                [candidate.inside] + Self.lying(candidate.first, after: lowers, before: uppers).map { .atom($0) }
                    + [inside(candidate.first)]
            )
        }
        if isBoundless {
            alternatives.append(groups.isEmpty ? back : .all([Self.back(groups), back]))
        }
        
        return Self.defined(TimeConstraint(formula: .any(alternatives)), by: read.definitions)
    }
    
    /// Where no instant of it lies in a set, `outside` where the instant at an edge, or just past it, does not: none of
    /// the first instants of it the set may hold (`candidates(from:reader:)`) lies in both, and, where it reaches back
    /// without end, the set does not as well, `back`.
    private func missing(
        firsts: [Edge],
        back: TimeFormula,
        reader: TimeFormReader,
        outside: (Edge) -> TimeFormula
    ) -> DefinitionalForm {
        guard let read = try? candidates(from: firsts, reader: reader) else { return DefinitionalForm(.unknown) }
        
        var conjuncts = read.candidates.map { candidate in
            let beyond = Self.lying(candidate.first, after: lowers, before: uppers).flatMap { $0.negation() }
            
            return TimeFormula.any([candidate.outside] + beyond.map { .atom($0) } + [outside(candidate.first)])
        }
        if isBoundless {
            conjuncts.append((groups.isEmpty ? back : .all([Self.back(groups), back])).negation())
        }
        
        return Self.defined(TimeConstraint(formula: .all(conjuncts)), by: read.definitions)
    }
    
    /// Where no instant of it lies in the stretch from `start` up to the first of `ends` as
    /// `misses(from:absent:ends:isEndedEarlier:reader:)` reads it, where `start` is read so: the set from `start`'s
    /// personal time, or reaching back where it is `nil`, that holds no instant at or past an end given there.
    private func missing(
        from start: PersonalPoint?,
        ends: [(reading: PersonalPoint?, given: TimeConstraint)],
        isEndedEarlier: Bool,
        reader: TimeFormReader
    ) -> DefinitionalForm {
        let placed = start.map { reader.node(at: $0, from: origin) }
        let firsts = placed.map { [(node: $0.node, isInclusive: true)] } ?? []
        let back: TimeFormula = start == nil ? .always : .never
        let missed = missing(firsts: firsts, back: back, reader: reader) { first in
            var outside: [TimeFormula] = []
            if let placed {
                outside.append(.atom(.difference(from: placed.node, to: first.node, most: Bound(0, isStrict: true))))
            }
            let instant = PersonalPoint(node: first.node, origin: origin)
            for end in ends {
                let reached = end.reading.map { $0.isAtMost(instant, isStrict: false) } ?? .always
                let ending = isEndedEarlier
                    ? compare(end.reading, start).or(reached)
                    : compare(start, end.reading).and(reached)
                outside.append(end.given.and(ending).formula)
            }
            
            return .any(outside)
        }
        
        return Self.placing(missed, at: placed?.atoms ?? [], where: start?.condition ?? .always)
    }
    
    /// The instants that may be the first of it in a set whose lower bounds are `firsts`, beside its own and its
    /// stretches', each with where it lies in its unions and in a stretch of each group and where not, and the atoms
    /// that place them: each lower bound, and, for each union, the starts of the windows near it and of its first
    /// window. A union's windows never start earlier as their granules move on, so its first instant at or past a bound
    /// is the bound or one of those starts, and the first instant of them all is the least of those.
    private func candidates(
        from firsts: [Edge],
        reader: TimeFormReader
    ) throws(TimeOverflow) -> (
        definitions: [TimeAtom],
        candidates: [(first: Edge, inside: TimeFormula, outside: TimeFormula)]
    ) {
        var definitions: [TimeAtom] = []
        var candidates: [(first: Edge, inside: TimeFormula, outside: TimeFormula)] = []
        var seen = Set<[Int]>()
        var chains: [WindowChain] = []
        let bounds = lowers + firsts + groups.flatMap { $0.compactMap(\.lower) }
        for first in bounds where seen.insert([first.node, first.isInclusive ? 1 : 0]).inserted {
            guard let unions else {
                candidates.append((first: first, inside: .always, outside: .never))
                continue
            }
            
            var inside: [TimeFormula] = []
            var outside: [TimeFormula] = []
            for union in unions {
                let chain = try reader.chain(of: union, around: first.node)
                inside += chain.holding.map { window in
                    TimeFormula.all(window.membership(of: first.node).map { .atom($0) })
                }
                outside += chain.holding.map { TimeConstraint(alternatives: $0.complement(of: first.node)).formula }
                chains.append(chain)
            }
            candidates.append((first: first, inside: .any(inside), outside: .all(outside)))
        }
        for union in unions ?? [] {
            if let earliest = try reader.earliest(of: union) {
                chains.append(earliest)
            }
        }
        for chain in chains {
            definitions += chain.definitions
            candidates += chain.starts.map { start in
                (
                    first: (node: start.node, isInclusive: true),
                    inside: .all(start.conditions.map { .atom($0) }),
                    outside: TimeConstraint(alternatives: start.exclusions).formula
                )
            }
        }
        guard !groups.isEmpty else { return (definitions: definitions, candidates: candidates) }
        
        let placed = candidates.map { candidate in
            let lying = Self.lying(candidate.first, in: groups)
            
            return (
                first: candidate.first,
                inside: TimeFormula.all([candidate.inside, lying]),
                outside: TimeFormula.any([candidate.outside, lying.negation()])
            )
        }
        
        return (definitions: definitions, candidates: placed)
    }
    
    /// `constraint` with the atoms that place the nodes it reads beside it, as its definitions.
    private static func defined(_ constraint: TimeConstraint, by atoms: [TimeAtom]) -> DefinitionalForm {
        DefinitionalForm(constraint, definitions: atoms.isEmpty ? [] : [TimeConstraint(atoms)])
    }
    
    /// `form` read of a point whose node `atoms` place, where the point is read so, `condition`.
    private static func placing(
        _ form: DefinitionalForm,
        at atoms: [TimeAtom],
        where condition: TimeFormula
    ) -> DefinitionalForm {
        let placed = atoms.isEmpty ? [] : [TimeConstraint(atoms)]
        
        return DefinitionalForm(
            TimeConstraint(formula: .all([condition, form.constraint.formula])),
            definitions: placed + form.definitions
        )
    }
    
    /// Where `first`'s personal time is at most `second`'s; `nil` is before every point.
    private func compare(_ first: PersonalPoint?, _ second: PersonalPoint?) -> TimeConstraint {
        guard let first else { return .always }
        guard let second else { return .never }
        
        return first.isAtMost(second, isStrict: false)
    }
}
