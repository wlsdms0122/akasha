//
//  LinkForm.swift
//  Akasha
//

/// A link read as where it puts one of its nodes: at `added[0] + added[1] - taken`, less a length within `range`.
struct LinkForm {
    // MARK: - Property
    private let node: Int
    private let added: [Int]
    private let taken: Int
    private let range: DistanceRange
    
    // MARK: - Initializer
    /// `nil` where the link reads the node twice, or no length lies within its range. `representatives` gives, by node,
    /// the one that stands for it, a fixed distance from it, as which `node` is given.
    init?(_ link: DifferenceLink, placing node: Int, representatives: [Int]) {
        let forms = [link, link.reversed].flatMap { link in
            [
                (node: link.from, added: [link.to, link.baseFrom], taken: link.baseTo, range: link.range),
                (node: link.baseTo, added: [link.to, link.baseFrom], taken: link.from, range: link.range)
            ]
        }
        let placing = forms.filter { representatives[$0.node] == node }
        guard placing.count == 1, let form = placing.first else { return nil }
        if let least = form.range.least, let most = form.range.most {
            guard least.negated.adding(most).isSatisfiable else { return nil }
        }
        
        self.node = form.node
        self.added = form.added
        self.taken = form.taken
        self.range = form.range
    }
    
    // MARK: - Public
    /// Whether every placement of `others`, among which are those the link reads or stand for them, leaves
    /// the node an instant the link and each bound of the closed `matrix` between it and one of them allow: no bound on
    /// the one side of the node lies closer than the link's on the other reaches.
    func isPlaced(in matrix: DistanceMatrix, among others: Set<Int>) -> Bool {
        others.allSatisfy { other in
            // The node is at most `added[0] + added[1] - taken - least` and at least `other - most(node, other)`.
            let above = most(from: added, taken: [taken, other], in: matrix)
            let below = most(from: [taken, other], taken: added, in: matrix)
            
            return allows(above, past: range.least, to: matrix.most(from: node, to: other))
                && allows(below, past: range.most?.negated, to: matrix.most(from: other, to: node))
        }
    }
    
    // MARK: - Private
    /// The most the sum of `ends` lies past that of `starts`, read from the bounds of either way of pairing them.
    private func most(from starts: [Int], taken ends: [Int], in matrix: DistanceMatrix) -> Bound? {
        [(0, 1), (1, 0)].compactMap { first, second in
            matrix.most(from: starts[0], to: ends[first]).flatMap { one in
                matrix.most(from: starts[1], to: ends[second]).map { one.adding($0) }
            }
        }.min { $0.isTighter(than: $1) }
    }
    
    /// Whether an instant is left between the link's bound at `length` on the one side of the node, `nil` for none, and
    /// `bound` on the other, wherever the others lie no further apart than `reach`.
    private func allows(_ reach: Bound?, past length: Bound?, to bound: Bound?) -> Bool {
        guard let length, let bound else { return true }
        guard let reach else { return false }
        
        let needed = reach.value + length.value
        
        return needed < bound.value
            || needed == bound.value && (reach.isStrict || !length.isStrict && !bound.isStrict)
    }
}
