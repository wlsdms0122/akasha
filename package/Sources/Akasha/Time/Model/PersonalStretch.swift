//
//  PersonalStretch.swift
//  Akasha
//

/// The personal times at which something holds of a stage, as an age, a fluent or knowing does: from `start`, at which
/// it comes to hold, up to and not including the first of `ends` given at or after it, or none where the start is
/// absent. Where `isEndedEarlier`, an end given before the start leaves it empty as well, as a change before the
/// instant of coming to know does.
struct PersonalStretch {
    // MARK: - Property
    /// A point read as the one of `readings` whose condition holds, `nil` lying before every instant, or none of them
    /// where `absent` holds.
    typealias Point = (readings: [PersonalPoint?], absent: TimeConstraint)
    /// A point in world time, `node` `nil` before every instant, and the truth node of whether it is read, `nil` where
    /// it always is.
    typealias Place = (node: Int?, isRead: Int?)
    
    /// What ends it, where `given` holds.
    enum End {
        case change(Point, given: TimeConstraint)
        /// The lapse of its own start, read as each reading of it is.
        case own(Point)
        /// The lapse of another start, read as each reading of `from`, which ends it where that start is given at or
        /// after its own.
        case lapse(Point, from: Point, given: TimeConstraint)
    }
    
    let start: Point
    let ends: [End]
    let isEndedEarlier: Bool
    
    // MARK: - Initializer
    init(start: Point, ends: [End], isEndedEarlier: Bool = false) {
        self.start = start
        self.ends = ends
        self.isEndedEarlier = isEndedEarlier
    }
    
    // MARK: - Public
    /// Each reading of an end where it starts at the reading at `index` of its start, with where it is given.
    func ends(from index: Int) -> [(reading: PersonalPoint?, given: TimeConstraint)] {
        ends.flatMap { end -> [(reading: PersonalPoint?, given: TimeConstraint)] in
            switch end {
            case let .change(point, given):
                return point.readings.map { (reading: $0, given: given) }
                
            case let .own(point):
                return [(reading: point.readings[index], given: .always)]
                
            case let .lapse(point, from, given):
                return zip(point.readings, from.readings).map { reading, other in
                    (reading: reading, given: given.and(PersonalPoint.compare(start.readings[index], other)))
                }
            }
        }
    }
    
    /// The instants with a personal time in it, of a stage whose personal time runs with world time: `placed` gives
    /// where it would reach a point, `nil` for one read in no history.
    func instants(placed: (Point) -> Place?) -> InstantSet {
        func isRead(_ point: Place) -> TimeConstraint {
            point.isRead.map { ChoiceTable.truth(of: $0, isNegated: false) } ?? .always
        }
        // Where the first lies no later than the second; `nil` is before every instant.
        func order(_ first: Place, _ second: Place) -> TimeConstraint {
            guard let firstNode = first.node else { return .always }
            guard let secondNode = second.node else { return .never }
            
            return TimeConstraint([.difference(from: secondNode, to: firstNode, most: Bound(0))])
        }
        // Every instant where `condition` does not hold.
        func unless(_ condition: TimeConstraint) -> InstantSet {
            .condition(holds: condition.negation(), fails: condition)
        }
        
        guard let from = placed(start) else { return .none }
        
        let lower = from.node.map { (node: $0, isInclusive: true) }
        var sets = [InstantSet.stretch(TimeStretch(lower: lower, upper: nil, condition: .always))]
        sets.append(from.isRead.map(InstantSet.init(whereTrue:)) ?? unless(start.absent))
        for end in ends {
            let point: Point
            var given = TimeConstraint.always
            switch end {
            case let .change(change, isGiven):
                point = change
                given = isGiven
                
            case let .own(lapse):
                point = lapse
                
            case let .lapse(lapse, other, isGiven):
                guard let otherStart = placed(other) else { continue }
                
                point = lapse
                given = isGiven.and(order(from, otherStart))
            }
            guard let read = placed(point) else { continue }
            
            given = given.and(isRead(read))
            
            var before: [InstantSet] = []
            if let node = read.node {
                let upper = (node: node, isInclusive: false)
                before.append(.stretch(TimeStretch(lower: nil, upper: upper, condition: .always)))
            }
            if isEndedEarlier {
                sets.append(unless(given.and(order(read, from))))
            } else {
                given = given.and(order(from, read))
            }
            sets.append(.any([unless(given)] + before))
        }
        
        return .all(sets)
    }
    
    // MARK: - Private
}
