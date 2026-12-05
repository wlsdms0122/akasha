//
//  PartWindow.swift
//  Akasha
//

/// The window of a part list in a granule of its unit, in the calendar's own last unit (AKASHA-3, Instants and
/// granules): from `from` after the granule's start up to `to` after it, or after the granule's end where
/// `isToFromEnd`, which a window running into the next granule is where the granule's own length is not known.
struct PartWindow: Equatable {
    // MARK: - Property
    let from: Int
    let to: Int
    let isToFromEnd: Bool
    
    // MARK: - Initializer
    init(from: Int, to: Int, isToFromEnd: Bool) {
        self.from = from
        self.to = to
        self.isToFromEnd = isToFromEnd
    }
    
    // MARK: - Public
    // MARK: - Private
}
