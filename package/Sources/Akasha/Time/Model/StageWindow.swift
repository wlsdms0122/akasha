//
//  StageWindow.swift
//  Akasha
//

// The instants of a time that form one interval: from the latest of `lowers` to the earliest of `uppers`, each bound
// a node, itself allowed where `isInclusive`, read in the personal time of a stage whose origin is `origin` (AKASHA-8,
// Personal time). The stage's start and stop bound the instants it holds. `definitions` place the nodes the bounds
// lean on and hold in every placement.
//
// A proposition fails at every instant of it where each stretch over which the proposition holds misses it.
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
    // The instants of it that the stage of `frame` holds, read in that stage's personal time.
    func within(_ frame: StageFrame) -> StageWindow {
        let bounded = bounded(by: frame)
        
        return StageWindow(
            definitions: definitions,
            lowers: bounded.lowers,
            uppers: bounded.uppers,
            origin: frame.origin
        )
    }
    
    // Where it holds no instant: an upper bound lies before a lower one.
    func emptiness() -> TimeConstraint {
        TimeConstraint(alternatives: lowers.flatMap { lower in
            uppers.map { upper -> [TimeAtom] in
                let isStrict = lower.isInclusive && upper.isInclusive
                
                return [.difference(from: lower.node, to: upper.node, most: Bound(0, isStrict: isStrict))]
            }
        })
    }
    
    // Where the stage of `frame` holds an instant of it; `nil` past the limit of alternatives.
    func meeting(_ frame: StageFrame) -> TimeConstraint? {
        bounded(by: frame).emptiness().negation()
    }
    
    // Where every instant's personal time is less than `point`'s, or at most it where not `isStrict`. `nil` lies
    // before every instant.
    func precedes(_ point: PersonalPoint?, isStrict: Bool) -> TimeConstraint {
        guard let point else { return .never }
        
        return TimeConstraint(alternatives: uppers.map { upper in
            [PersonalPoint(node: upper.node, origin: origin).atMost(point, isStrict: isStrict && upper.isInclusive)]
        })
    }
    
    // Where `point`'s personal time is less than every instant's, or at most it where not `isStrict`. `nil` lies
    // before every instant.
    func follows(_ point: PersonalPoint?, isStrict: Bool) -> TimeConstraint {
        guard let point else { return .always }
        
        return TimeConstraint(alternatives: lowers.map { lower in
            [point.atMost(PersonalPoint(node: lower.node, origin: origin), isStrict: isStrict && lower.isInclusive)]
        })
    }
    
    // Where no instant lies from `start` to `end`, both included, in world time.
    func misses(from start: Int, to end: Int) -> TimeConstraint? {
        emptiness()
            .or(precedes(PersonalPoint(node: start, origin: origin), isStrict: true))?
            .or(follows(PersonalPoint(node: end, origin: origin), isStrict: true))
    }
    
    // Where no instant lies in the stretch from one of `starts`, the personal time at which something comes to hold,
    // up to and not including the first of `ends` given at or after it, or where `absent` holds and there is no
    // stretch. A start or end of `nil` lies before every instant. Where `isEndedEarlier`, an end given before the start
    // leaves the stretch empty as well, as a change before the instant of coming to know does. `nil` past the limit
    // of alternatives.
    func misses(
        from starts: [PersonalPoint?],
        absent: TimeConstraint,
        ends: [(reading: PersonalPoint?, given: TimeConstraint)],
        isEndedEarlier: Bool
    ) -> TimeConstraint? {
        guard var result = emptiness().or(absent) else { return nil }
        
        for start in starts {
            guard let before = result.or(precedes(start, isStrict: true)) else { return nil }
            
            result = before
            for end in ends {
                let reached = follows(end.reading, isStrict: false)
                let ending = isEndedEarlier
                    ? compare(end.reading, start).or(reached)
                    : compare(start, end.reading).and(reached)
                guard
                    let ending,
                    let ended = end.given.and(ending),
                    let joined = result.or(ended)
                else {
                    return nil
                }
                
                result = joined
            }
        }
        
        return result
    }
    
    // MARK: - Private
    // The same instants and reading, bounded by the stage of `frame` as well.
    private func bounded(by frame: StageFrame) -> StageWindow {
        StageWindow(
            definitions: definitions,
            lowers: lowers + (frame.start.map { [(node: $0, isInclusive: true)] } ?? []),
            uppers: uppers + (frame.stop.map { [(node: $0, isInclusive: true)] } ?? []),
            origin: origin
        )
    }
    
    // Where `first`'s personal time is at most `second`'s; `nil` is before every point.
    private func compare(_ first: PersonalPoint?, _ second: PersonalPoint?) -> TimeConstraint {
        guard let first else { return .always }
        guard let second else { return .never }
        
        return TimeConstraint([first.atMost(second, isStrict: false)])
    }
}
