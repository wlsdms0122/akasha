//
//  GridUnit.swift
//  Akasha
//

/// A unit whose granules a point may be held to: a unit of the chain by its level, or a cycle of `per` granules of
/// the chain unit at `level`, one of which begins at that unit's granule `startIndex`.
enum GridUnit: Hashable {
    // MARK: - Property
    case chain(level: Int)
    case cycle(level: Int, per: BigInteger, startIndex: BigInteger)
    
    var level: Int {
        switch self {
        case let .chain(level):
            return level
            
        case let .cycle(level, _, _):
            return level
        }
    }
    
    /// How many granules of `level` one granule of it holds, and so lies from one of its starts to the next.
    var stride: BigInteger {
        guard case let .cycle(_, per, _) = self else { return 1 }
        
        return per
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// The cycle whose granules begin `count` granules of its unit after this one's; a chain unit is itself.
    func moved(by count: BigInteger) -> GridUnit {
        guard case let .cycle(level, per, startIndex) = self else { return self }
        
        return .cycle(level: level, per: per, startIndex: startIndex + count)
    }
    
    /// Whether it is `unit` or a unit after it: a chain unit after `unit`'s level, or of that level where `unit` is a
    /// cycle, whose units after it are its own unit and the chain units after that.
    func isAtOrAfter(_ unit: GridUnit) -> Bool {
        guard self != unit else { return true }
        guard case .chain = self else { return false }
        guard case .cycle = unit else { return level > unit.level }
        
        return level >= unit.level
    }
    
    // MARK: - Private
}
