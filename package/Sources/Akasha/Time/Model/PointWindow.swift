//
//  PointWindow.swift
//  Akasha
//

/// The instants one time form allows a point: from `lower` up to `upper`, where `conditions` hold too. `definitions`
/// place the nodes the edges lean on, such as the granule holding an anchor, and hold in every placement, so they hold
/// on both sides. A point lies outside past an edge or where one of `exclusions` holds; a window that is not
/// `isComplementable`, one of numbers past `Int`'s range, has an outside that is not read. `union` describes, apart
/// from any one point, the instants of a form that are a union of windows.
struct PointWindow {
    // MARK: - Property
    let definitions: [TimeAtom]
    let conditions: [TimeAtom]
    let exclusions: [[TimeAtom]]
    let lower: WindowEdge?
    let upper: WindowEdge?
    let isComplementable: Bool
    let union: WindowUnion?
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom] = [],
        conditions: [TimeAtom] = [],
        exclusions: [[TimeAtom]] = [],
        lower: WindowEdge?,
        upper: WindowEdge?,
        isComplementable: Bool = true,
        union: WindowUnion? = nil
    ) {
        self.definitions = definitions
        self.conditions = conditions
        self.exclusions = exclusions
        self.lower = lower
        self.upper = upper
        self.isComplementable = isComplementable
        self.union = union
    }
    
    /// A form whose numbers leave `Int`'s range, which no placement meets, inside or out.
    init(overflow: TimeOverflow) {
        self.init(conditions: [.never], lower: nil, upper: nil, isComplementable: false)
    }
    
    /// The window of the union of windows `union` describes, of which only `members` can hold `point`: inside where
    /// `conditions` hold, and outside where every member's outside holds, each way of it one way of each member's, with
    /// the members' `definitions` among its own.
    init(
        definitions: [TimeAtom],
        conditions: [TimeAtom],
        members: [PointWindow],
        for point: Int,
        union: WindowUnion
    ) throws(TimeOverflow) {
        var ways: [[TimeAtom]] = [[]]
        for member in members {
            let outside = try member.ways(outside: point)
            ways = ways.flatMap { way in outside.map { way + $0 } }
        }
        self.init(
            definitions: definitions + members.flatMap(\.definitions),
            conditions: conditions,
            exclusions: ways,
            lower: nil,
            upper: nil,
            isComplementable: members.allSatisfy(\.isComplementable),
            union: union
        )
    }
    
    // MARK: - Public
    /// The same window, its form's instants described apart from any one point by `union`.
    func described(by union: WindowUnion) -> PointWindow {
        PointWindow(
            definitions: definitions,
            conditions: conditions,
            exclusions: exclusions,
            lower: lower,
            upper: upper,
            isComplementable: isComplementable,
            union: union
        )
    }
    
    /// The atoms of `point` lying inside.
    func membership(of point: Int) -> [TimeAtom] {
        var atoms = definitions + conditions
        do {
            if let lower {
                atoms.append(try lower.atom(of: point, isLower: true))
            }
            if let upper {
                atoms.append(try upper.atom(of: point, isLower: false))
            }
        } catch {
            return [.never]
        }
        
        return atoms
    }
    
    /// The ways `point` lies outside; `.unknown` where they are not known.
    func complement(of point: Int) -> [[TimeAtom]] {
        guard isComplementable else { return [definitions + [.unknown]] }
        
        do {
            return try ways(outside: point).map { definitions + $0 }
        } catch {
            return [[.never]]
        }
    }
    
    // MARK: - Private
    /// The ways `point` lies outside, without `definitions`: one of `exclusions`, or past an edge.
    private func ways(outside point: Int) throws(TimeOverflow) -> [[TimeAtom]] {
        var ways = exclusions
        if let lower {
            ways.append([try lower.outside(of: point, isLower: true)])
        }
        if let upper {
            ways.append([try upper.outside(of: point, isLower: false)])
        }
        
        return ways
    }
}
