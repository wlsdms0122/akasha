//
//  CellInterval.swift
//  Akasha
//

/// An interval of cells, both ends held, a side unbounded where `nil`. Cell `2t` is the instant `t` and cell `2t + 1`
/// the instants strictly between `t` and `t + 1`, so an interval of instants bounded by whole instants is an interval
/// of cells.
struct CellInterval: Equatable {
    // MARK: - Property
    let least: BigInteger?
    let most: BigInteger?
    
    /// The instants it holds: from an instant held, or after it where the first cell lies between two, to an instant
    /// held, or before it where the last cell lies between two.
    var range: DistanceRange {
        let from = least.map { Bound($0.flooredDivision(by: 2), isStrict: !($0 % 2).isZero) }
        let to = most.map { cell in
            let isBetween = !(cell % 2).isZero
            
            return Bound(cell.flooredDivision(by: 2) + (isBetween ? 1 : 0), isStrict: isBetween)
        }
        
        return DistanceRange(least: from, most: to)
    }
    
    var isBounded: Bool {
        least != nil && most != nil
    }
    
    /// Its two halves, split at a cell between its ends; `nil` where it is one cell or unbounded.
    var halves: [CellInterval]? {
        guard let least, let most, least < most else { return nil }
        
        let middle = (least + most).flooredDivision(by: 2)
        
        return [CellInterval(least: least, most: middle), CellInterval(least: middle + 1, most: most)]
    }
    
    // MARK: - Initializer
    init(least: BigInteger?, most: BigInteger?) {
        self.least = least
        self.most = most
    }
    
    /// The cells of a range whose ends are whole instants; `nil` where it holds none.
    init?(_ range: DistanceRange) {
        let least = range.least.map { $0.value * 2 + ($0.isStrict ? 1 : 0) }
        let most = range.most.map { $0.value * 2 - ($0.isStrict ? 1 : 0) }
        if let least, let most, least > most {
            return nil
        }
        
        self.init(least: least, most: most)
    }
    
    /// The cells every instant of which the range holds; `nil` where it holds none whole.
    init?(within range: RealRange) {
        let least = range.least.map { bound in
            bound.rational.ceiling * 2 + (bound.rational.isInteger && !bound.delta.isZero ? 1 : 0)
        }
        let most = range.most.map { bound in
            bound.rational.floor * 2 - (bound.rational.isInteger && !bound.delta.isZero ? 1 : 0)
        }
        if let least, let most, least > most {
            return nil
        }
        
        self.init(least: least, most: most)
    }
    
    /// The cells some instant of which the range, which holds one, holds.
    init(covering range: RealRange) {
        let least = range.least.map(\.lowerIntegerBound)
        let most = range.most.map(\.upperIntegerBound)
        
        self.init(
            least: least.map { $0.value * 2 + ($0.isStrict ? 1 : 0) },
            most: most.map { $0.value * 2 - ($0.isStrict ? 1 : 0) }
        )
    }
    
    // MARK: - Public
    /// The cells `other` does not hold, in ascending order.
    func subtracting(_ other: CellInterval) -> [CellInterval] {
        let isBefore = other.most.flatMap { most in least.map { most < $0 } } ?? false
        let isAfter = other.least.flatMap { least in most.map { least > $0 } } ?? false
        guard !isBefore, !isAfter else { return [self] }
        
        var rest: [CellInterval] = []
        if let start = other.least, least.map({ $0 < start }) ?? true {
            rest.append(CellInterval(least: least, most: start - 1))
        }
        if let end = other.most, most.map({ end < $0 }) ?? true {
            rest.append(CellInterval(least: end + 1, most: most))
        }
        
        return rest
    }
    
    /// The atoms under which the node lies within it.
    func atoms(holding node: Int) -> [TimeAtom] {
        var atoms: [TimeAtom] = []
        if let most = range.most {
            atoms.append(.difference(from: 0, to: node, most: most))
        }
        if let least = range.least {
            atoms.append(.difference(from: node, to: 0, most: least.negated))
        }
        
        return atoms
    }
    
    // MARK: - Private
}
