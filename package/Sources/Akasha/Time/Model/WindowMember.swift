//
//  WindowMember.swift
//  Akasha
//

/// One window of a union of windows (`WindowUnion`), in one granule: from `lower`, which it holds, up to `upper`, which
/// it does not, admitted where `conditions` hold and not where one of `exclusions` does. `definitions` place the nodes
/// its edges lean on and hold in every placement.
struct WindowMember {
    // MARK: - Property
    let definitions: [TimeAtom]
    let conditions: [TimeAtom]
    let exclusions: [[TimeAtom]]
    /// `offset` past `node`: the window's first instant.
    let lower: (node: Int, offset: BigInteger)
    let upper: WindowEdge
    
    /// The instants it allows a point.
    var window: PointWindow {
        PointWindow(
            definitions: definitions,
            conditions: conditions,
            exclusions: exclusions,
            lower: WindowEdge(node: lower.node, offset: lower.offset, isInclusive: true),
            upper: upper
        )
    }
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom],
        conditions: [TimeAtom] = [],
        exclusions: [[TimeAtom]] = [],
        lower: (node: Int, offset: BigInteger),
        upper: WindowEdge
    ) {
        self.definitions = definitions
        self.conditions = conditions
        self.exclusions = exclusions
        self.lower = lower
        self.upper = upper
    }
    
    // MARK: - Public
    /// The same window, its `definitions` before `atoms`.
    func adding(_ atoms: [TimeAtom]) -> WindowMember {
        WindowMember(
            definitions: atoms + definitions,
            conditions: conditions,
            exclusions: exclusions,
            lower: lower,
            upper: upper
        )
    }
    
    /// The same window, admitted only where `conditions` hold as well and not where one of `exclusions` does.
    func admitted(where conditions: [TimeAtom], unless exclusions: [[TimeAtom]]) -> WindowMember {
        WindowMember(
            definitions: definitions,
            conditions: self.conditions + conditions,
            exclusions: self.exclusions + exclusions,
            lower: lower,
            upper: upper
        )
    }
    
    // MARK: - Private
}
