//
//  StrongComponents.swift
//  Akasha
//

/// The strong components of a network's distance graph: two nodes are of one where each is bounded after the other, so
/// that the distance between them lies in a finite range, and the ends of a step and the nodes of a link are of one.
/// Between two components the bounds run one way at most, which orders them: one held at or after another comes after.
struct StrongComponents {
    // MARK: - Property
    /// The nodes of each component, ascending, the components in order.
    let members: [[Int]]
    /// The place of node 0's component.
    let anchor: Int
    
    // MARK: - Initializer
    /// Those of the graph of the bounds `matrix` holds, with the ends of each step and link of `atoms` tied.
    init(of matrix: DistanceMatrix, tying atoms: [TimeAtom]) {
        let count = matrix.count
        var isBounded = (0..<count).map { from in (0..<count).map { matrix.isBounded(from: from, to: $0) } }
        var isClosed = true
        for nodes in atoms.compactMap(\.tied) {
            for from in nodes {
                for to in nodes where !isBounded[from][to] {
                    isBounded[from][to] = true
                    isClosed = false
                }
            }
        }
        if !isClosed {
            for middle in 0..<count {
                for from in 0..<count where isBounded[from][middle] {
                    for to in 0..<count where isBounded[middle][to] {
                        isBounded[from][to] = true
                    }
                }
            }
        }
        
        // A node is bounded from every node a node of its component is, and from more than any before it is.
        let depths = isBounded.map { row in row.filter { $0 }.count }
        var members: [[Int]] = []
        var isPlaced = [Bool](repeating: false, count: count)
        for node in 0..<count where !isPlaced[node] {
            let component = (node..<count).filter { isBounded[node][$0] && isBounded[$0][node] }
            component.forEach { isPlaced[$0] = true }
            members.append(component)
        }
        members.sort { (depths[$0[0]], $0[0]) < (depths[$1[0]], $1[0]) }
        
        self.members = members
        self.anchor = members.firstIndex { $0[0] == 0 } ?? 0
    }
    
    // MARK: - Public
    // MARK: - Private
}
