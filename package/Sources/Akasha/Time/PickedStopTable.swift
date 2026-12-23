//
//  PickedStopTable.swift
//  Akasha
//

/// The stop nodes no stop may belong to in some history, by node. A constraint is read through it so that each atom
/// that reads such a node holds what it means in the history: as written where a stop is picked for the stage, and
/// where none is, as it holds with the node past every instant.
struct PickedStopTable {
    // MARK: - Property
    private let stops: [Int: PickedStop]
    
    // MARK: - Initializer
    init(stops: [Int: PickedStop]) {
        self.stops = stops
    }
    
    // MARK: - Public
    func reading(_ constraint: TimeConstraint) -> TimeConstraint {
        guard !stops.isEmpty else { return constraint }
        
        return TimeConstraint(formula: reading(constraint.formula), defined: constraint.defined)
    }
    
    /// Where the stop node lies at a stop: where the stop is picked for its stage, and always for a node not in it.
    func lying(_ node: Int) -> TimeConstraint {
        stops[node].map { TimeConstraint(formula: $0.picked) } ?? .always
    }
    
    /// Where the stop node lies past every instant: where no stop is picked for its stage, and never for a node not in
    /// it.
    func unpicked(_ node: Int) -> TimeConstraint {
        stops[node].map { TimeConstraint(formula: $0.unpicked) } ?? .never
    }
    
    // MARK: - Private
    private func reading(_ formula: TimeFormula) -> TimeFormula {
        switch formula {
        case let .atom(atom):
            return reading(atom)
            
        case let .conjunction(children):
            return .all(children.map { reading($0) })
            
        case let .disjunction(children):
            return .any(children.map { reading($0) })
        }
    }
    
    /// Each stop node the atom reads, taken in turn: the atom where its stop is picked, or else what it holds with
    /// the node past every instant. A distance that grows without end with the node meets an upper bound never and a
    /// lower bound always; a granule a node past every instant lies in is not known, nor is a distance with such
    /// nodes on both of its sides.
    private func reading(_ atom: TimeAtom) -> TimeFormula {
        var read = TimeFormula.atom(atom)
        var sides: [Int: [PickedStop]] = [:]
        for (node, sign) in signs(of: atom) {
            guard let stop = stops[node] else { continue }
            
            let range: DistanceRange
            switch atom {
            case let .difference(_, _, most):
                range = DistanceRange(least: nil, most: most)
                
            case let .link(link):
                range = link.range
                
            case .alignment, .step, .never, .unknown:
                read = .any([.all([read, stop.picked]), .all([stop.unpicked, .atom(.unknown)])])
                continue
            }
            let isMet = sign > 0 ? range.most == nil : range.least == nil
            read = isMet ? .any([read, stop.unpicked]) : .all([read, stop.picked])
            sides[sign.signum(), default: []].append(stop)
        }
        guard let rising = sides[1], let falling = sides[-1] else { return read }
        
        let defined = TimeFormula.any([.all(rising.map(\.picked)), .all(falling.map(\.picked))])
        let undefined = TimeFormula.all([.any(rising.map(\.unpicked)), .any(falling.map(\.unpicked)), .atom(.unknown)])
        
        return .any([.all([read, defined]), undefined])
    }
    
    /// By node, the sign it is read with in the atom's distance, for nodes the distance grows or falls with.
    private func signs(of atom: TimeAtom) -> [(node: Int, sign: Int)] {
        var signs: [Int: Int] = [:]
        switch atom {
        case let .difference(from, to, _):
            signs[to, default: 0] += 1
            signs[from, default: 0] -= 1
            
        case let .link(link):
            signs[link.to, default: 0] += 1
            signs[link.from, default: 0] -= 1
            signs[link.baseTo, default: 0] -= 1
            signs[link.baseFrom, default: 0] += 1
            
        case .alignment, .step, .never, .unknown:
            return atom.nodes.map { (node: $0, sign: 1) }
        }
        
        return signs.filter { $0.value != 0 }.sorted { $0.key < $1.key }.map { (node: $0.key, sign: $0.value) }
    }
}
