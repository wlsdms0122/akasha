//
//  LinkElimination.swift
//  Akasha
//

/// The links of a settled network that a distance between nodes they do not place can be read without. A node that one
/// link alone reads, and that the bounds tie to the others no closer than the link does, can be put where the link
/// needs it in every placement of the others, so both are left out; then a link that read a node with it may be the
/// only one to read another. Nodes a fixed distance apart are read as one.
struct LinkElimination {
    // MARK: - Property
    /// The nodes left out, in order, each with the place of its link among the network's atoms.
    private let eliminated: [(node: Int, atom: Int)]
    /// By node, the least node a fixed distance from it, which stands for it.
    private let representatives: [Int]
    /// By atom left out, the nodes it reads, each as the one that stands for it.
    private let read: [Int: [Int]]
    
    // MARK: - Initializer
    /// Reads `atoms`, those of a settled network that are no differences, over its bounds.
    init(of atoms: [TimeAtom], in matrix: DistanceMatrix) {
        var representatives: [Int] = []
        var standing: [Int] = []
        for node in 0..<matrix.count {
            let representative = standing.first { matrix.distance(from: $0, to: node).only != nil }
            representatives.append(representative ?? node)
            if representative == nil {
                standing.append(node)
            }
        }
        
        let nodes = atoms.map { atom in atom.nodes.map { representatives[$0] } }
        var readers: [Int: Set<Int>] = [:]
        for (index, read) in nodes.enumerated() {
            for node in read {
                readers[node, default: []].insert(index)
            }
        }
        var left = Set(standing)
        var eliminated: [(node: Int, atom: Int)] = []
        var candidates = readers.keys.sorted()
        while let node = candidates.popLast() {
            guard
                node != 0,
                left.contains(node),
                let atom = readers[node]?.first,
                readers[node]?.count == 1,
                case let .link(link) = atoms[atom],
                let form = LinkForm(link, placing: node, representatives: representatives),
                form.isPlaced(in: matrix, among: left.subtracting([node]))
            else {
                continue
            }
            
            eliminated.append((node: node, atom: atom))
            left.remove(node)
            for other in nodes[atom] {
                readers[other]?.remove(atom)
                candidates.append(other)
            }
        }
        
        self.eliminated = eliminated
        self.representatives = representatives
        self.read = Dictionary(uniqueKeysWithValues: eliminated.map { ($0.atom, nodes[$0.atom]) })
    }
    
    // MARK: - Public
    /// The places of the atoms a distance between `nodes` is read without: those of the nodes left out but where one
    /// of `nodes` needs one of them. No atom kept reads a node left out.
    func unneeded(reading nodes: [Int]) -> Set<Int> {
        var needed = Set(nodes.map { representatives[$0] })
        var unneeded: Set<Int> = []
        for (node, atom) in eliminated {
            if needed.contains(node) {
                needed.formUnion(read[atom] ?? [])
            } else {
                unneeded.insert(atom)
            }
        }
        
        return unneeded
    }
    
    // MARK: - Private
}
