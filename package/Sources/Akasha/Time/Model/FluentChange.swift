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
    /// The node of the lapse of a start whose effect holds `lasts` (AKASHA-5, Lapses).
    let lapse: Int?
    
    // MARK: - Initializer
    init(isStart: Bool, readings: [PersonalPoint?], lapse: Int? = nil) {
        self.isStart = isStart
        self.readings = readings
        self.lapse = lapse
    }
    
    // MARK: - Public
    /// The lapse where the start is read as `reading`: in the same stage, so from the same personal origin.
    func lapse(at reading: PersonalPoint?) -> PersonalPoint? {
        guard let lapse, let reading else { return nil }
        
        return PersonalPoint(node: lapse, origin: reading.origin)
    }
    
    // MARK: - Private
}
