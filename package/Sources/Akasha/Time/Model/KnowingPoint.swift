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
    
    // MARK: - Initializer
    init(
        kind: KnowingKind,
        readings: [PersonalPoint],
        given: TimeConstraint = .always,
        absent: TimeConstraint = .never
    ) {
        self.kind = kind
        self.readings = readings
        self.given = given
        self.absent = absent
    }
    
    // MARK: - Public
    // MARK: - Private
}
