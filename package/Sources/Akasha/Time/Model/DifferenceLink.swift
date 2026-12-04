//
//  DifferenceLink.swift
//  Akasha
//

// How far `to` lies after `from`, less how far `baseTo` lies after `baseFrom`, lies within `range`. Personal time
// carried from one stage to another, or read in two stages, ties two distances this way, which no single difference
// bound states (AKASHA-8, Personal time).
struct DifferenceLink {
    // MARK: - Property
    let from: Int
    let to: Int
    let baseFrom: Int
    let baseTo: Int
    let range: DistanceRange
    
    // The same condition read from the base: `baseTo - baseFrom - (to - from)` lies within the negated range.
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
    
    // The same condition over the other pair of distances: `(baseFrom - from) - (baseTo - to)` is the same number.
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
    // The links of which one holds where this one does not: below its least, or above its most.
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
    
    // MARK: - Private
}
