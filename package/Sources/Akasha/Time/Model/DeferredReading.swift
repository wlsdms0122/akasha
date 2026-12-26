//
//  DeferredReading.swift
//  Akasha
//

/// A reading of a position in a loose place that is put off until it is asked for (`DeferredReadings`).
struct DeferredReading {
    // MARK: - Property
    /// The loose place a position leads into.
    let place: String
    /// The record whose constraints it is read for; `nil` for a question's.
    let record: String?
    /// The branch it is read in; `nil` in a world without branches.
    let branch: String?
    /// The instant read.
    let instant: Int
    /// Those whose position is read through it.
    var entities: Set<String>
    /// The truth node that stands for it; `nil` for constraints held where it is asked for.
    let node: Int?
    /// That its node is not true with one that stands for the opposite, whatever record either is read for: known
    /// without reading either, as no history has both.
    let exclusion: TimeConstraint
    /// Reads its constraints, with those the definitions given gain of the nodes they read.
    let read: (TruthDefinitions) -> [TimeConstraint]
    /// What `read` gave, once it was asked for.
    var constraints: [TimeConstraint]?
    
    /// What holds where it is not asked for: its node is false.
    var unasked: [TimeConstraint] {
        node.map { [ChoiceTable.truth(of: $0, isNegated: true)] } ?? []
    }
    
    // MARK: - Initializer
    init(
        place: String,
        record: String?,
        branch: String?,
        instant: Int,
        entities: Set<String>,
        node: Int?,
        exclusion: TimeConstraint = .always,
        read: @escaping (TruthDefinitions) -> [TimeConstraint]
    ) {
        self.place = place
        self.record = record
        self.branch = branch
        self.instant = instant
        self.entities = entities
        self.node = node
        self.exclusion = exclusion
        self.read = read
    }
    
    // MARK: - Public
    // MARK: - Private
}
