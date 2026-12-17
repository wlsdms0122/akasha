//
//  WindowUnion.swift
//  Akasha
//

/// The instants of a time form that are a union of windows, one in each admitted granule of a carrier, whose starts
/// and ends never move back as the granule moves on and which reach past their own granule into no more than a fixed
/// count of admitted granules. Each window starts at its lower edge's node, admitted where its `conditions` hold and
/// not where one of its `exclusions` does. `definitions` place the nodes the windows lean on, in every placement.
struct WindowUnion {
    // MARK: - Property
    /// The windows around a node, and the atoms that place them (`windows(around:)`).
    typealias Around = (atoms: [TimeAtom], holding: [PointWindow], next: PointWindow)
    /// A window, and the atoms that place it, which hold in every placement.
    typealias Placed = (atoms: [TimeAtom], window: PointWindow)
    
    let definitions: [TimeAtom]
    /// The start of the first admitted granule; `nil` where an admitted granule starts before every instant.
    private let first: Int?
    private let around: (Int) throws(TimeOverflow) -> Around
    private let starting: (Int) throws(TimeOverflow) -> Placed
    private let makeNode: () -> Int
    
    /// Whether the admitted granules have a first, so that none starts before every instant.
    var isBoundedBelow: Bool {
        first != nil
    }
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom],
        first: Int?,
        around: @escaping (Int) throws(TimeOverflow) -> Around,
        starting: @escaping (Int) throws(TimeOverflow) -> Placed,
        makeNode: @escaping () -> Int
    ) {
        self.definitions = definitions
        self.first = first
        self.around = around
        self.starting = starting
        self.makeNode = makeNode
    }
    
    // MARK: - Public
    /// The windows around `node`: those of the latest admitted granule starting at or before it and of the few admitted
    /// before that, the only ones that can hold it, and that of the next admitted granule, with the atoms that place
    /// them, which hold in every placement.
    func windows(around node: Int) throws(TimeOverflow) -> Around {
        try around(node)
    }
    
    /// The window of the first admitted granule, with the atoms that place it, which hold in every placement; `nil`
    /// where an admitted granule starts before every instant.
    func earliest() throws(TimeOverflow) -> Placed? {
        guard let first else { return nil }
        
        return try starting(first)
    }
    
    /// The node whose time less `origin` is `point`'s personal time, and the atoms that place it, which hold in every
    /// placement: `point`'s own node where it is read from `origin`.
    func node(at point: PersonalPoint, from origin: Int) -> (node: Int, atoms: [TimeAtom]) {
        guard point.origin != origin else { return (node: point.node, atoms: []) }
        
        let node = makeNode()
        let link = DifferenceLink(
            from: origin,
            to: node,
            baseFrom: point.origin,
            baseTo: point.node,
            range: DistanceRange(least: Bound(0), most: Bound(0))
        )
        
        return (node: node, atoms: [.link(link)])
    }
    
    // MARK: - Private
}
