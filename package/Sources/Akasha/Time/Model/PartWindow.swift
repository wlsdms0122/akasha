//
//  PartWindow.swift
//  Akasha
//

/// The window of a part list in a granule of its unit, in the calendar's own last unit: from `from` after the granule's
/// start up to `to` after it, or after the granule's end where `isToFromEnd`, which a window running into the next
/// granule is where the granule's own length is not known.
struct PartWindow: Equatable {
    // MARK: - Property
    let from: BigInteger
    let to: BigInteger
    let isToFromEnd: Bool
    
    // MARK: - Initializer
    init(from: BigInteger, to: BigInteger, isToFromEnd: Bool) {
        self.from = from
        self.to = to
        self.isToFromEnd = isToFromEnd
    }
    
    // MARK: - Public
    // MARK: - Private
}
