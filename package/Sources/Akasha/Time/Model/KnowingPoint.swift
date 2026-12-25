//
//  KnowingPoint.swift
//  Akasha
//

/// A change or a way of an entity knowing an event or a proposition, or a change of it believing a proposition, at one
/// of `readings`, each its point read in a stage it may count in. `given` holds where the record gives it in a history
/// and `absent` where it does not, each over-approximated on its own: a `public` way is given in a stage that holds the
/// event's end, and a `learns` of an event selector where the selector picks the event.
struct KnowingPoint {
    // MARK: - Property
    let kind: KnowingKind
    let readings: [PersonalPoint]
    let given: TimeConstraint
    let absent: TimeConstraint
    /// The value of the record that makes a start or a stop: a `participants` entry, `public`, or an effect; `nil` for
    /// a way.
    let source: RecordValue?
    /// The rank of the telling that makes a start (`TellingOrder`); `nil` where it has none.
    let rank: Int?
    /// The node of the lapse of a start whose effect holds `lasts`, and that `lasts`.
    private let lapsing: (node: Int, lasts: RecordValue)?
    
    var lapse: Int? {
        lapsing?.node
    }
    
    /// It as a change of the fluent of knowing or believing; `nil` for a way.
    var change: FluentChange? {
        guard kind != .way, let source else { return nil }
        
        return FluentChange(
            isStart: kind == .start,
            readings: readings,
            source: source,
            given: given,
            absent: absent,
            lapse: lapsing
        )
    }
    
    // MARK: - Initializer
    init(
        kind: KnowingKind,
        readings: [PersonalPoint],
        given: TimeConstraint = .always,
        absent: TimeConstraint = .never,
        source: RecordValue? = nil,
        rank: Int? = nil,
        lapse: (node: Int, lasts: RecordValue)? = nil
    ) {
        self.kind = kind
        self.readings = readings
        self.given = given
        self.absent = absent
        self.source = source
        self.rank = rank
        self.lapsing = lapse
    }
    
    // MARK: - Public
    /// The lapse where the start is read as `reading`: in the same stage, so from the same personal origin.
    func lapse(at reading: PersonalPoint) -> PersonalPoint? {
        lapse.map { reading.moved(to: $0) }
    }
    
    // MARK: - Private
}
