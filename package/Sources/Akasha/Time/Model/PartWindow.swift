//
//  PartWindow.swift
//  Akasha
//

/// The window of a part list in a granule of its unit, in the calendar's own last unit, laid from the granule of `unit`
/// that starts in it: the granule itself, or, where the first part is of a cycle over granules of different lengths,
/// the cycle moved on to begin at the part's first. It runs from `from` after that start up to `to` after it, or, where
/// `closing` is given, after the first start of that unit past it: the granule's end for `unit` itself.
struct PartWindow: Equatable {
    // MARK: - Property
    let unit: GridUnit
    let from: BigInteger
    let to: BigInteger
    let closing: GridUnit?
    
    // MARK: - Initializer
    init(unit: GridUnit, from: BigInteger, to: BigInteger, closing: GridUnit?) {
        self.unit = unit
        self.from = from
        self.to = to
        self.closing = closing
    }
    
    // MARK: - Public
    // MARK: - Private
}
