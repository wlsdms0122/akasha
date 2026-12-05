//
//  StageFrame.swift
//  Akasha
//

/// The nodes of one stage. Outside a lived stretch its personal time at an instant is the instant less `origin`, so
/// personal time is a distance like any other (AKASHA-8, Personal time).
struct StageFrame {
    // MARK: - Property
    /// The start of its event; `nil` where the start is not recorded and the stage reaches back without end.
    let start: Int?
    /// Where its stop lies, which the stop that belongs to it binds; `nil` where no stop can, and the stage reaches on
    /// without end.
    let stop: Int?
    let origin: Int
    
    // MARK: - Initializer
    init(start: Int?, stop: Int?, origin: Int) {
        self.start = start
        self.stop = stop
        self.origin = origin
    }
    
    // MARK: - Public
    // MARK: - Private
}
