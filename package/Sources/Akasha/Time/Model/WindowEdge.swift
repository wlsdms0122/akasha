//
//  WindowEdge.swift
//  Akasha
//

/// One side of the instants a time form allows a point: `offset` after the node `node`, the side itself allowed where
/// `isInclusive`.
struct WindowEdge {
    // MARK: - Property
    let node: Int
    let offset: Int
    let isInclusive: Bool
    
    // MARK: - Initializer
    init(node: Int, offset: Int, isInclusive: Bool) {
        self.node = node
        self.offset = offset
        self.isInclusive = isInclusive
    }
    
    // MARK: - Public
    /// The point lies on this side of it, `isLower` where the edge is the window's start.
    func atom(of point: Int, isLower: Bool) throws(TimeOverflow) -> TimeAtom {
        isLower
            ? .difference(from: point, to: node, most: Bound(try offset.negated(), isStrict: !isInclusive))
            : .difference(from: node, to: point, most: Bound(offset, isStrict: !isInclusive))
    }
    
    /// The point lies past it, `isLower` where the edge is the window's start.
    func outside(of point: Int, isLower: Bool) throws(TimeOverflow) -> TimeAtom {
        isLower
            ? .difference(from: node, to: point, most: Bound(offset, isStrict: isInclusive))
            : .difference(from: point, to: node, most: Bound(try offset.negated(), isStrict: isInclusive))
    }
    
    // MARK: - Private
}
