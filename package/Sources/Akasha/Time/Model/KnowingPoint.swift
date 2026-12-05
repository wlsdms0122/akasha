//
//  KnowingPoint.swift
//  Akasha
//

/// A change or a way of an entity knowing an event or a proposition (AKASHA-4, Ways of knowing), or a change of it
/// believing a proposition (AKASHA-2, Claims), at one of `readings`, each its point read in a stage it may count in.
/// `given` holds where the record gives it in a history and `absent` where it does not, each over-approximated on its
/// own: a `public` way is given in a stage that holds the event's end, and a `learns` of an event selector where the
/// selector picks the event.
struct KnowingPoint {
    // MARK: - Property
    let kind: KnowingKind
    let readings: [PersonalPoint]
    let given: TimeConstraint
    let absent: TimeConstraint
    /// The node of the lapse of a start whose effect holds `lasts` (AKASHA-5, Lapses).
    let lapse: Int?
    
    // MARK: - Initializer
    init(
        kind: KnowingKind,
        readings: [PersonalPoint],
        given: TimeConstraint = .always,
        absent: TimeConstraint = .never,
        lapse: Int? = nil
    ) {
        self.kind = kind
        self.readings = readings
        self.given = given
        self.absent = absent
        self.lapse = lapse
    }
    
    // MARK: - Public
    /// The lapse where the start is read as `reading`: in the same stage, so from the same personal origin.
    func lapse(at reading: PersonalPoint) -> PersonalPoint? {
        lapse.map { PersonalPoint(node: $0, origin: reading.origin) }
    }
    
    // MARK: - Private
}
