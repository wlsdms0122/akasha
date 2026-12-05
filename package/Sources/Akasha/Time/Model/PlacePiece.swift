//
//  PlacePiece.swift
//  Akasha
//

/// A run of place numbers (`PlaceContainment`) that a place contains alike at an instant: always, never, or where it
/// contains the mover whose `within` the run lies under, with no other mover between.
struct PlacePiece {
    // MARK: - Property
    let run: ClosedRange<Int>
    /// The mover the run goes with; `nil` where the run lies in the place, or out of it, in every history.
    let mover: String?
    /// Where `mover` is `nil`, whether the run lies in the place.
    let isInside: Bool
    
    // MARK: - Initializer
    init(run: ClosedRange<Int>, mover: String?, isInside: Bool) {
        self.run = run
        self.mover = mover
        self.isInside = isInside
    }
    
    // MARK: - Public
    /// Whether the piece goes with the same mover, or lies alike, as `other`.
    func isAlike(_ other: PlacePiece) -> Bool {
        mover == other.mover && isInside == other.isInside
    }
    
    /// The piece with its run reaching `upper`.
    func extended(to upper: Int) -> PlacePiece {
        PlacePiece(run: run.lowerBound...upper, mover: mover, isInside: isInside)
    }
    
    // MARK: - Private
}
