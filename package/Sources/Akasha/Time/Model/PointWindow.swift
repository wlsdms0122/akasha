//
//  PointWindow.swift
//  Akasha
//

/// The instants one time form allows a point: from `lower` up to `upper`, where `conditions` hold too. `definitions`
/// place the nodes the edges lean on, such as the granule holding an anchor, and hold in every placement, so they hold
/// on both sides. A point lies outside past an edge or where one of `exclusions` holds.
struct PointWindow {
    // MARK: - Property
    let definitions: [TimeAtom]
    let conditions: [TimeAtom]
    let exclusions: [[TimeAtom]]
    let lower: WindowEdge?
    let upper: WindowEdge?
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom] = [],
        conditions: [TimeAtom] = [],
        exclusions: [[TimeAtom]] = [],
        lower: WindowEdge?,
        upper: WindowEdge?
    ) {
        self.definitions = definitions
        self.conditions = conditions
        self.exclusions = exclusions
        self.lower = lower
        self.upper = upper
    }
    
    /// The window of a union of windows of which only `members` can hold `point`: inside where `conditions` hold, and
    /// outside where every member's outside holds, each way of it one way of each member's, with the members'
    /// `definitions` among its own.
    init(definitions: [TimeAtom], conditions: [TimeAtom], members: [PointWindow], for point: Int) {
        var ways: [[TimeAtom]] = [[]]
        for member in members {
            let outside = member.ways(outside: point)
            ways = ways.flatMap { way in outside.map { way + $0 } }
        }
        self.init(
            definitions: definitions + members.flatMap(\.definitions),
            conditions: conditions,
            exclusions: ways,
            lower: nil,
            upper: nil
        )
    }
    
    // MARK: - Public
    /// The atoms of `point` lying inside.
    func membership(of point: Int) -> [TimeAtom] {
        var atoms = definitions + conditions
        if let lower {
            atoms.append(lower.atom(of: point, isLower: true))
        }
        if let upper {
            atoms.append(upper.atom(of: point, isLower: false))
        }
        
        return atoms
    }
    
    /// The ways `point` lies outside.
    func complement(of point: Int) -> [[TimeAtom]] {
        ways(outside: point).map { definitions + $0 }
    }
    
    // MARK: - Private
    /// The ways `point` lies outside, without `definitions`: one of `exclusions`, or past an edge.
    private func ways(outside point: Int) -> [[TimeAtom]] {
        var ways = exclusions
        if let lower {
            ways.append([lower.outside(of: point, isLower: true)])
        }
        if let upper {
            ways.append([upper.outside(of: point, isLower: false)])
        }
        
        return ways
    }
}
