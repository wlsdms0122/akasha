//
//  StageWindow.swift
//  Akasha
//

/// The instants of a time that form one interval: from the latest of `lowers` to the earliest of `uppers`, a bound
/// itself allowed where `isInclusive`, read in the personal time of a stage whose origin is `origin`. `definitions`
/// place the nodes the bounds lean on and hold in every placement. A proposition fails at every instant of it where
/// each stretch over which it holds misses it.
struct StageWindow {
    // MARK: - Property
    let definitions: [TimeAtom]
    let lowers: [(node: Int, isInclusive: Bool)]
    let uppers: [(node: Int, isInclusive: Bool)]
    let origin: Int
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom],
        lowers: [(node: Int, isInclusive: Bool)],
        uppers: [(node: Int, isInclusive: Bool)],
        origin: Int = 0
    ) {
        self.definitions = definitions
        self.lowers = lowers
        self.uppers = uppers
        self.origin = origin
    }
    
    // MARK: - Public
    /// The instants of it that the stage of `frame` holds, read in that stage's personal time.
    func within(_ frame: StageFrame) -> StageWindow {
        let bounded = bounded(by: frame)
        
        return StageWindow(
            definitions: definitions,
            lowers: bounded.lowers,
            uppers: bounded.uppers,
            origin: frame.origin
        )
    }
    
    /// Where it holds no instant: an upper bound lies before a lower one.
    func emptiness() -> TimeConstraint {
        TimeConstraint(alternatives: lowers.flatMap { lower in
            uppers.map { upper -> [TimeAtom] in
                let isStrict = lower.isInclusive && upper.isInclusive
                
                return [.difference(from: lower.node, to: upper.node, most: Bound(0, isStrict: isStrict))]
            }
        })
    }
    
    /// Where the stage of `frame` holds an instant of it.
    func meeting(_ frame: StageFrame) -> TimeConstraint {
        bounded(by: frame).emptiness().negation()
    }
    
    /// Where an instant of it lies in a stage of each of `groups` (`meeting(stretches:)`).
    func meeting(each groups: [[StageFrame]]) -> TimeConstraint {
        meeting(stretches: groups.map { $0.map(TimeStretch.init) })
    }
    
    /// Where an instant of it lies in a stretch of each of `groups`. The instants it shares with one stretch of each
    /// group begin at a lower bound of it or of a stretch, or just past one not allowed, or reach back without end, so
    /// it holds where one of those first instants lies in it and in a stretch of each group: one alternative for each
    /// lower bound, so it grows with the stretches and not with the ways to pick one of each group.
    func meeting(stretches groups: [[TimeStretch]]) -> TimeConstraint {
        var alternatives: [TimeFormula] = []
        if lowers.isEmpty {
            alternatives.append(.all(groups.map { group in
                .any(group.filter { $0.lower == nil }.map(\.condition.formula))
            }))
        }
        var seen = Set<[Int]>()
        let firsts = (lowers + groups.flatMap { $0.compactMap(\.lower) }).filter { first in
            seen.insert([first.node, first.isInclusive ? 1 : 0]).inserted
        }
        for first in firsts {
            let inside = TimeConstraint(lying(first, after: lowers, before: uppers)).formula
            alternatives.append(.all([inside] + groups.map {
                .any($0.map { stretch in
                    .all([stretch.condition.formula] + lying(
                        first,
                        after: stretch.lower.map { [$0] } ?? [],
                        before: stretch.upper.map { [$0] } ?? []
                    ).map { .atom($0) })
                })
            }))
        }
        
        return TimeConstraint(formula: .any(alternatives))
    }
    
    /// Where every instant's personal time is less than `point`'s, or at most it where not `isStrict`. `nil` lies
    /// before every instant.
    func precedes(_ point: PersonalPoint?, isStrict: Bool) -> TimeConstraint {
        guard let point else { return .never }
        
        return uppers.reduce(.never) { result, upper in
            result.or(PersonalPoint(node: upper.node, origin: origin).isAtMost(
                point,
                isStrict: isStrict && upper.isInclusive
            ))
        }
    }
    
    /// Where `point`'s personal time is less than every instant's, or at most it where not `isStrict`. `nil` lies
    /// before every instant.
    func follows(_ point: PersonalPoint?, isStrict: Bool) -> TimeConstraint {
        guard let point else { return .always }
        
        return lowers.reduce(.never) { result, lower in
            result.or(point.isAtMost(
                PersonalPoint(node: lower.node, origin: origin),
                isStrict: isStrict && lower.isInclusive
            ))
        }
    }
    
    /// Where no instant lies from `start` to `end`, both included, in world time.
    func misses(from start: Int, to end: Int) -> TimeConstraint {
        emptiness()
            .or(precedes(PersonalPoint(node: start, origin: origin), isStrict: true))
            .or(follows(PersonalPoint(node: end, origin: origin), isStrict: true))
    }
    
    /// Where no instant lies in the stretch from one of `starts`, the personal time at which something comes to hold,
    /// up to and not including the first of `ends` given at or after it, or where `absent` holds and there is no
    /// stretch. A start or end of `nil` lies before every instant. Where `isEndedEarlier`, an end given before the
    /// start leaves the stretch empty as well, as a change before the instant of coming to know does.
    func misses(
        from starts: [PersonalPoint?],
        absent: TimeConstraint,
        ends: [(reading: PersonalPoint?, given: TimeConstraint)],
        isEndedEarlier: Bool
    ) -> TimeConstraint {
        var result = emptiness().or(absent)
        for start in starts {
            result = result.or(precedes(start, isStrict: true))
            for end in ends {
                let reached = follows(end.reading, isStrict: false)
                let ending = isEndedEarlier
                    ? compare(end.reading, start).or(reached)
                    : compare(start, end.reading).and(reached)
                result = result.or(end.given.and(ending))
            }
        }
        
        return result
    }
    
    // MARK: - Private
    /// The same instants and reading, bounded by the stage of `frame` as well.
    private func bounded(by frame: StageFrame) -> StageWindow {
        StageWindow(
            definitions: definitions,
            lowers: lowers + (frame.start.map { [(node: $0, isInclusive: true)] } ?? []),
            uppers: uppers + (frame.stop.map { [(node: $0, isInclusive: true)] } ?? []),
            origin: origin
        )
    }
    
    /// Where the instant at `first`'s node, or the instants just past it where it is not `isInclusive`, lie after each
    /// of `lowers` and before each of `uppers`, each bound itself allowed where `isInclusive`.
    private func lying(
        _ first: (node: Int, isInclusive: Bool),
        after lowers: [(node: Int, isInclusive: Bool)],
        before uppers: [(node: Int, isInclusive: Bool)]
    ) -> [TimeAtom] {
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
    
    /// Where `first`'s personal time is at most `second`'s; `nil` is before every point.
    private func compare(_ first: PersonalPoint?, _ second: PersonalPoint?) -> TimeConstraint {
        guard let first else { return .always }
        guard let second else { return .never }
        
        return first.isAtMost(second, isStrict: false)
    }
}
