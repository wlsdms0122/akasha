//
//  DifferenceLink.swift
//  Akasha
//

/// How far `to` lies after `from`, less how far `baseTo` lies after `baseFrom`, lies within `range`. Personal time
/// carried from one stage to another, or read in two stages, ties two distances this way, which no single difference
/// bound states (AKASHA-8, Personal time).
struct DifferenceLink {
    // MARK: - Property
    let from: Int
    let to: Int
    let baseFrom: Int
    let baseTo: Int
    let range: DistanceRange
    
    /// The same condition read from the base: `baseTo - baseFrom - (to - from)` lies within the negated range.
    var reversed: DifferenceLink {
        // A bound whose negation leaves `Int`'s range is dropped, which only loosens the link.
        let least = range.most.flatMap { bound in
            (try? bound.value.negated()).map { Bound($0, isStrict: bound.isStrict) }
        }
        let most = range.least.flatMap { bound in
            (try? bound.value.negated()).map { Bound($0, isStrict: bound.isStrict) }
        }
        
        return DifferenceLink(
            from: baseFrom,
            to: baseTo,
            baseFrom: from,
            baseTo: to,
            range: DistanceRange(least: least, most: most)
        )
    }
    
    /// The same condition over the other pair of distances: `(baseFrom - from) - (baseTo - to)` is the same number.
    var crossed: DifferenceLink {
        DifferenceLink(from: from, to: baseFrom, baseFrom: to, baseTo: baseTo, range: range)
    }
    
    // MARK: - Initializer
    init(from: Int, to: Int, baseFrom: Int, baseTo: Int, range: DistanceRange) {
        self.from = from
        self.to = to
        self.baseFrom = baseFrom
        self.baseTo = baseTo
        self.range = range
    }
    
    // MARK: - Public
    /// The links of which one holds where this one does not: below its least, or above its most.
    func negation() -> [DifferenceLink] {
        var links: [DifferenceLink] = []
        if let least = range.least {
            let most = Bound(least.value, isStrict: !least.isStrict)
            links.append(DifferenceLink(
                from: from,
                to: to,
                baseFrom: baseFrom,
                baseTo: baseTo,
                range: DistanceRange(least: nil, most: most)
            ))
        }
        if let most = range.most {
            let least = Bound(most.value, isStrict: !most.isStrict)
            links.append(DifferenceLink(
                from: from,
                to: to,
                baseFrom: baseFrom,
                baseTo: baseTo,
                range: DistanceRange(least: least, most: nil)
            ))
        }
        
        return links
    }
    
    /// The same link with each node `numbers` holds read as its number there.
    func renumbered(_ numbers: [Int: Int]) -> DifferenceLink {
        DifferenceLink(
            from: numbers[from] ?? from,
            to: numbers[to] ?? to,
            baseFrom: numbers[baseFrom] ?? baseFrom,
            baseTo: numbers[baseTo] ?? baseTo,
            range: range
        )
    }
    
    /// The bounds the link puts on its first distance, read from the base distance's bounds: each the most one node
    /// lies after the other.
    func narrowings(in matrix: DistanceMatrix) -> [(from: Int, to: Int, most: Bound)] {
        let base = matrix.distance(from: baseFrom, to: baseTo)
        var result: [(from: Int, to: Int, most: Bound)] = []
        if let most = base.most, let extra = range.most, let bound = try? most.adding(extra) {
            result.append((from: from, to: to, most: bound))
        }
        if
            let least = base.least,
            let extra = range.least,
            let bound = try? least.adding(extra),
            let value = try? bound.value.negated()
        {
            result.append((from: to, to: from, most: Bound(value, isStrict: bound.isStrict)))
        }
        
        return result
    }
    
    // MARK: - Private
}
