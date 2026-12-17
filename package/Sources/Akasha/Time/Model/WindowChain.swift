//
//  WindowChain.swift
//  Akasha
//

/// The windows of a union of windows (`WindowUnion`) near a node: `holding`, the only ones that can hold it, and the
/// `starts` of those and of the next admitted one, among which lies the union's first instant past it. `definitions`
/// place the nodes they lean on and hold in every placement.
struct WindowChain {
    // MARK: - Property
    /// A window's first instant, which it holds: the instant at `node`, in the union where `conditions` hold and
    /// outside where one of `exclusions` does.
    typealias Start = (node: Int, conditions: [TimeAtom], exclusions: [[TimeAtom]])
    
    let definitions: [TimeAtom]
    let holding: [PointWindow]
    let starts: [Start]
    
    // MARK: - Initializer
    init(definitions: [TimeAtom], holding: [PointWindow], starts: [Start]) {
        self.definitions = definitions
        self.holding = holding
        self.starts = starts
    }
    
    // MARK: - Public
    // MARK: - Private
}
