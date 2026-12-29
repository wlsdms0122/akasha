//
//  Lapse.swift
//  Akasha
//

/// The lapse of a start whose effect holds `lasts`, read in the start's stage: `start` and `point` are the start's
/// reading and the lapse's.
struct Lapse {
    // MARK: - Property
    let start: PersonalPoint
    let point: PersonalPoint
    
    // MARK: - Initializer
    init(start: PersonalPoint, point: PersonalPoint) {
        self.start = start
        self.point = point
    }
    
    // MARK: - Public
    /// Where it happens, no change in `others` lying after the start and at or before it, as one constraint for each
    /// change, all of which hold; and where it does not, as one. `others` are the fluent's other changes but lapses,
    /// each at one of its `readings`, `nil` before every point, and counting where its `given` holds and not where its
    /// `absent` does.
    func happening(
        among others: [(readings: [PersonalPoint?], given: TimeConstraint, absent: TimeConstraint)]
    ) -> (happens: [TimeConstraint], fails: TimeConstraint) {
        var happens: [TimeConstraint] = []
        var fails = TimeConstraint.never
        for other in others {
            var isOutside = other.absent
            var isWithin = TimeConstraint.never
            for case let reading? in other.readings {
                isOutside = isOutside
                    .or(reading.isAtMost(start, isStrict: false))
                    .or(point.isAtMost(reading, isStrict: true))
                isWithin = isWithin.or(
                    start.isAtMost(reading, isStrict: true).and(reading.isAtMost(point, isStrict: false))
                )
            }
            if other.readings.contains(where: { $0 == nil }) {
                isOutside = .always
            }
            happens.append(isOutside)
            fails = fails.or(other.given.and(isWithin))
        }
        
        return (happens: happens, fails: fails)
    }
    
    /// Where the lapse happens and where it does not over the readings of its start, one of which a history has, each
    /// read as `happening(among:)` reads it; a start with no reading has no lapse.
    static func joined(
        _ readings: [(happens: [TimeConstraint], fails: TimeConstraint)]
    ) -> (happens: [TimeConstraint], fails: [TimeConstraint]) {
        guard !readings.isEmpty else { return (happens: [.never], fails: [.always]) }
        guard readings.count != 1 else { return (happens: readings[0].happens, fails: [readings[0].fails]) }
        
        let happens = readings.reduce(TimeConstraint.never) { result, reading in
            result.or(reading.happens.reduce(TimeConstraint.always) { $0.and($1) })
        }
        let fails = readings.reduce(TimeConstraint.never) { $0.or($1.fails) }
        
        return (happens: [happens], fails: [fails])
    }
    
    // MARK: - Private
}
