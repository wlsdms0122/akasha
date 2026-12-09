//
//  LastChangeRule.swift
//  Akasha
//

/// The last change of a fluent of an entity at the instant a proposition reads it at, in a stage the reference may
/// mean there: a change given at or before the instant that no other change follows at or before it, a start whose
/// lapse lies at or before the instant not among them, its lapse in its place, or no change.
struct LastChangeRule {
    // MARK: - Property
    private let stageReader: StageTimeReader
    private let map: StageMap
    
    // MARK: - Initializer
    init(stageReader: StageTimeReader, map: StageMap) {
        self.stageReader = stageReader
        self.map = map
    }
    
    // MARK: - Public
    /// Each change `changes` gives on a line of the entity, each lapse, and no change, with where it is the last; `nil`
    /// where it is not read. A change follows only where it is given, and fails to only where it is absent.
    func lastChanges(
        of entity: String,
        stage: String?,
        at moment: Moment,
        changes: ([String?: Set<StageKey>]) -> [FluentChange]?
    ) -> [LastChange]? {
        guard
            map.tracksPersonalTime(of: entity),
            let point = stageReader.point(of: moment, isNegated: false)
        else {
            return nil
        }
        
        let lines = stageReader.lines(of: entity, stage: stage, at: point.node, event: nil)
        guard !lines.isEmpty else { return nil }
        
        var base = [TimeConstraint(point.atoms)]
        if let stage {
            base.append(TimeConstraint(map.holding(
                StageKey(entity: entity, start: stage),
                from: point.node,
                to: point.node
            )))
        }
        var found: [LastChange] = []
        for (reading, line) in lines {
            guard let line, let changes = changes(line) else { return nil }
            
            for (change, constraints) in cases(at: reading, among: changes) {
                guard !constraints.contains(where: \.isNever) else { continue }
                
                let cases = [base + constraints]
                if let index = found.firstIndex(where: { $0.change == change }) {
                    found[index] = LastChange(change: change, cases: found[index].cases + cases)
                } else {
                    found.append(LastChange(change: change, cases: cases))
                }
            }
        }
        
        return found
    }
    
    // MARK: - Private
    /// Each change at each of its readings, each lapse, and no change, with the constraints under which it is the last
    /// at `reading`.
    private func cases(
        at reading: PersonalPoint,
        among changes: [FluentChange]
    ) -> [(change: RecordValue?, constraints: [TimeConstraint])] {
        // No other change lies after `index`'s, read as `at`, and at or before the instant, and, where `isLapsing`,
        // no lapse of a start before it does.
        func unfollowed(_ index: Int, at: PersonalPoint?, isLapsing: Bool) -> [TimeConstraint] {
            changes.indices.filter { $0 != index }.map { other in
                changes[other].absent.or(some(of: changes[other]) { otherReading in
                    let unfollowed = compare(otherReading, at, isStrict: false)
                        .or(compare(reading, otherReading, isStrict: true))
                    guard isLapsing, let lapse = changes[other].lapse(at: otherReading) else { return unfollowed }
                    
                    let after = compare(reading, lapse, isStrict: true)
                    
                    return unfollowed.and(compare(otherReading, at, isStrict: true).or(after))
                })
            }
        }
        var cases: [(change: RecordValue?, constraints: [TimeConstraint])] = []
        for (index, change) in changes.enumerated() {
            for at in change.readings {
                let lapse = change.lapse(at: at)
                let unlapsed = lapse.map { [compare(reading, $0, isStrict: true)] } ?? []
                cases.append((
                    change: change.source,
                    constraints: [change.given, compare(at, reading, isStrict: false)] + unlapsed
                        + unfollowed(index, at: at, isLapsing: true)
                ))
                if let lapse, let lasts = change.lasts {
                    cases.append((
                        change: lasts,
                        constraints: [change.given, compare(lapse, reading, isStrict: false)]
                            + unfollowed(index, at: at, isLapsing: false)
                    ))
                }
            }
        }
        cases.append((change: nil, constraints: changes.map { change in
            change.absent.or(some(of: change) { compare(reading, $0, isStrict: true) })
        }))
        
        return cases
    }
    
    /// Where some reading of the change meets `constraint`.
    private func some(of change: FluentChange, _ constraint: (PersonalPoint?) -> TimeConstraint) -> TimeConstraint {
        change.readings.reduce(TimeConstraint.never) { $0.or(constraint($1)) }
    }
    
    /// Where `first`'s personal time is at most `second`'s, or less where `isStrict`; `nil` is before every point.
    private func compare(_ first: PersonalPoint?, _ second: PersonalPoint?, isStrict: Bool) -> TimeConstraint {
        guard let first else { return second == nil && isStrict ? .never : .always }
        guard let second else { return .never }
        
        return TimeConstraint([first.atMost(second, isStrict: isStrict)])
    }
}
