//
//  FluentChange.swift
//  Akasha
//

/// A start or a stop of a fluent (AKASHA-5, Fluents), at one of `readings`, each the end of its event read in a stage
/// its effect's reference may mean; `nil` where it comes before every point, as an entity's `attributes` and
/// `relations` do.
struct FluentChange {
    // MARK: - Property
    let isStart: Bool
    let readings: [PersonalPoint?]
    /// The value of the record that makes it: an effect, or an entry of an entity's `attributes` or `relations`.
    let source: RecordValue
    /// The node of the lapse of a start whose effect holds `lasts` (AKASHA-5, Lapses).
    let lapse: Int?
    /// The effect's `lasts`, where it has a lapse.
    let lasts: RecordValue?
    
    // MARK: - Initializer
    init(
        isStart: Bool,
        readings: [PersonalPoint?],
        source: RecordValue,
        lapse: (node: Int, lasts: RecordValue)? = nil
    ) {
        self.isStart = isStart
        self.readings = readings
        self.source = source
        self.lapse = lapse?.node
        self.lasts = lapse?.lasts
    }
    
    // MARK: - Public
    /// The lapse where the start is read as `reading`: in the same stage, so from the same personal origin.
    func lapse(at reading: PersonalPoint?) -> PersonalPoint? {
        guard let lapse, let reading else { return nil }
        
        return PersonalPoint(node: lapse, origin: reading.origin)
    }
    
    // MARK: - Private
}
