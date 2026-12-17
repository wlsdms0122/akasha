//
//  LivedStretchOrigins.swift
//  Akasha
//

/// A lived stretch a stage's reading may hold, with the personal origins of that reading before and after it: personal
/// time at an instant before the stretch is the instant less `before`, and after it the instant less `after`.
struct LivedStretchOrigins: Equatable {
    // MARK: - Property
    let stretch: LivedStretch
    let before: Int
    let after: Int
    
    // MARK: - Initializer
    init(stretch: LivedStretch, before: Int, after: Int) {
        self.stretch = stretch
        self.before = before
        self.after = after
    }
    
    // MARK: - Public
    // MARK: - Private
}
