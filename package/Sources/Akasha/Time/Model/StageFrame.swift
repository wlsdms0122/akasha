//
//  StageFrame.swift
//  Akasha
//

/// The nodes of one stage. Outside a lived stretch its personal time at an instant is the instant less the personal
/// origin of the stretches before it, `origin` before every one, so personal time is a distance like any other.
struct StageFrame: Equatable {
    // MARK: - Property
    /// The start of its event; `nil` where the start is not recorded and the stage reaches back without end.
    let start: Int?
    /// Where its stop lies, which the stop that belongs to it binds; `nil` where no stop can, and the stage reaches on
    /// without end.
    let stop: Int?
    let origin: Int
    /// The lived stretches the reading may hold, in ascending order of their events' ids and then entries.
    let stretches: [LivedStretchOrigins]
    
    // MARK: - Initializer
    init(start: Int?, stop: Int?, origin: Int, stretches: [LivedStretchOrigins] = []) {
        self.start = start
        self.stop = stop
        self.origin = origin
        self.stretches = stretches
    }
    
    // MARK: - Public
    // MARK: - Private
}
