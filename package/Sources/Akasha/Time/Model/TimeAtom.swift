//
//  TimeAtom.swift
//  Akasha
//

/// One condition a placement of the points meets. Points and the instants a record's forms lean on are nodes, by
/// index; node 0 is instant 0 of the reference calendar.
enum TimeAtom: Hashable {
    // MARK: - Property
    /// `to` lies after `from` by at most `most`.
    case difference(from: Int, to: Int, most: Bound)
    /// `node` lies on a start of `granularity`, counted from `origin`, its calendar's start.
    case alignment(node: Int, origin: Int, Granularity)
    /// `to` lies where `step` maps `from`, both counted from `origin`.
    case step(from: Int, to: Int, origin: Int, GranuleStep)
    /// Two distances tied by `DifferenceLink`.
    case link(DifferenceLink)
    /// A number past `Int`'s range: no placement meets it.
    case never
    /// A condition the atoms cannot state: the search takes it as met, so it only loosens the network, and no
    /// placement is known to meet it.
    case unknown
    
    var isNever: Bool {
        guard case .never = self else { return false }
        
        return true
    }
    
    var isUnknown: Bool {
        guard case .unknown = self else { return false }
        
        return true
    }
    
    var isLink: Bool {
        guard case .link = self else { return false }
        
        return true
    }
    
    /// Whether it is a linear condition over the reals: a difference, a link, or one nothing meets.
    var isLinear: Bool {
        switch self {
        case .difference, .link, .never:
            return true
            
        case .alignment, .step, .unknown:
            return false
        }
    }
    
    var isDifference: Bool {
        guard case .difference = self else { return false }
        
        return true
    }
    
    /// The nodes the condition reads.
    var nodes: [Int] {
        switch self {
        case let .difference(from, to, _):
            return [from, to]
            
        case let .alignment(node, origin, _):
            return [node, origin]
            
        case let .step(from, to, origin, _):
            return [from, to, origin]
            
        case let .link(link):
            return link.nodes
            
        case .never, .unknown:
            return []
        }
    }
    
    /// The nodes it holds only where they move together: a step's two ends or a link's nodes.
    var tied: [Int]? {
        switch self {
        case let .step(from, to, _, _):
            return [from, to]
            
        case .link:
            return nodes
            
        case .difference, .alignment, .never, .unknown:
            return nil
        }
    }
    
    /// For a step in pieces, the steps of which one holds where it does.
    var pieces: [TimeAtom]? {
        guard case let .step(from, to, origin, .pieces(steps)) = self else { return nil }
        
        return steps.map { .step(from: from, to: to, origin: origin, $0) }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// Appends `nodes`, with no array made for a difference, as nearly every atom of a large formula is one.
    func appendNodes(to nodes: inout [Int]) {
        guard case let .difference(from, to, _) = self else {
            nodes += self.nodes
            
            return
        }
        
        nodes.append(from)
        nodes.append(to)
    }
    
    /// The atoms of which one holds where this one does not; `.unknown` where the atoms cannot state that, as for a
    /// granule's start. `.never` is not negated: its negation holds in every placement (`TimeFormula.negation()`).
    func negation() -> [TimeAtom] {
        switch self {
        case let .difference(from, to, most):
            return [.difference(from: to, to: from, most: Bound(-most.value, isStrict: !most.isStrict))]
            
        case let .link(link):
            return link.negation().map { .link($0) }
            
        case .alignment, .step, .never, .unknown:
            return [.unknown]
        }
    }
    
    /// Whether the condition reads `node`.
    func mentions(_ node: Int) -> Bool {
        nodes.contains(node)
    }
    
    /// The same condition with each node `numbers` holds read as its number there.
    func renumbered(_ numbers: [Int: Int]) -> TimeAtom {
        switch self {
        case let .difference(from, to, most):
            return .difference(from: numbers[from] ?? from, to: numbers[to] ?? to, most: most)
            
        case let .alignment(node, origin, granularity):
            return .alignment(node: numbers[node] ?? node, origin: numbers[origin] ?? origin, granularity)
            
        case let .step(from, to, origin, step):
            return .step(from: numbers[from] ?? from, to: numbers[to] ?? to, origin: numbers[origin] ?? origin, step)
            
        case let .link(link):
            return .link(link.renumbered(numbers))
            
        case .never:
            return .never
            
        case .unknown:
            return .unknown
        }
    }
    
    /// The differences that hold an alignment or a step as a placement that meets it does, `offset` being how far the
    /// second node lies after the first there: met by every placement that meets them. None for any other atom.
    func held(at offset: (_ from: Int, _ to: Int) -> BigInteger?) -> [TimeAtom] {
        let pairs: [(from: Int, to: Int)]
        switch self {
        case let .alignment(node, origin, _):
            pairs = [(from: origin, to: node)]
            
        case let .step(from, to, origin, _):
            pairs = [(from: origin, to: from), (from: origin, to: to)]
            
        case .difference, .link, .never, .unknown:
            pairs = []
        }
        
        return pairs.flatMap { from, to -> [TimeAtom] in
            guard let distance = offset(from, to) else { return [.never] }
            
            return [
                .difference(from: from, to: to, most: Bound(distance)),
                .difference(from: to, to: from, most: Bound(-distance))
            ]
        }
    }
    
    // MARK: - Private
}
