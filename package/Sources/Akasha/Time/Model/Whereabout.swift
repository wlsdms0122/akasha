//
//  Whereabout.swift
//  Akasha
//

/// A stay as `located` and the `travel` check read it (AKASHA-11, Whereabouts in one history): one an event gives, or a
/// **lasting** stay of a place, which its `within` gives from the start of its stage, or a `location` effect for it
/// from the end of its event. A lasting stay may begin before every instant and last past every one, and it lasts
/// until the earliest start of another move of its stage, a node of its own the history places.
struct Whereabout {
    // MARK: - Property
    let entity: String
    /// The stage the entry or effect names, where it names one.
    let stage: String?
    /// The stage a lasting stay is of; `nil` for a stay an event gives.
    let key: StageKey?
    /// The event that gives it; `nil` for the stay a place's `within` gives.
    let event: String?
    let place: String
    /// Its first instant; `nil` where it begins before every instant.
    let from: Int?
    /// Its last instant; `nil` where it lasts past every instant.
    let to: Int?
    /// Where given, the truth node of whether the stay ends at `to`: where it is false, it lasts past every instant.
    let isCut: Int?
    /// The `means` of the `location` effect that gives it.
    let means: String?
    let isLocation: Bool
    /// Whether the `location` effect that gives it has `way`.
    let isExplained: Bool
    
    /// The record that gives it: its event, or the place whose `within` gives it.
    var source: String {
        event ?? entity
    }
    
    var isLasting: Bool {
        key != nil
    }
    
    /// Its last instant, with the atoms under which it has one; `nil` where it lasts past every instant.
    var ending: StayEnding? {
        to.map { StayEnding(node: $0, atoms: isCut.map { Self.truth(of: $0, isNegated: false) } ?? []) }
    }
    
    /// Its instants in one history.
    var interval: StayInterval {
        StayInterval(from: from, ending: ending)
    }
    
    // MARK: - Initializer
    init(_ stay: Stay) {
        self.entity = stay.entity
        self.stage = stay.stage
        self.key = nil
        self.event = stay.event
        self.place = stay.place
        self.from = stay.from
        self.to = stay.to
        self.isCut = nil
        self.means = stay.means
        self.isLocation = stay.isLocation
        self.isExplained = stay.isExplained
    }
    
    /// A lasting stay of the stage `key`, given by the `location` effect `stay` or, without one, by `within`.
    init(lasting key: StageKey, at place: String, given stay: Stay?, from: Int?, to: Int?, isCut: Int?) {
        self.entity = key.entity
        self.stage = stay?.stage
        self.key = key
        self.event = stay?.event
        self.place = place
        self.from = from
        self.to = to
        self.isCut = isCut
        self.means = stay?.means
        self.isLocation = stay != nil
        self.isExplained = stay?.isExplained ?? false
    }
    
    // MARK: - Public
    /// Where the stay holds `node`.
    func inside(_ node: Int) -> TimeConstraint {
        var atoms: [TimeAtom] = []
        if let from {
            atoms.append(.difference(from: node, to: from, most: Bound(0)))
        }
        guard let to else { return TimeConstraint(atoms) }
        
        let ending = TimeAtom.difference(from: to, to: node, most: Bound(0))
        guard let isCut else { return TimeConstraint(atoms + [ending]) }
        
        return TimeConstraint(alternatives: [
            atoms + Self.truth(of: isCut, isNegated: true),
            atoms + Self.truth(of: isCut, isNegated: false) + [ending]
        ])
    }
    
    /// Where the stay does not hold `node`: it begins after it or ends before it.
    func outside(_ node: Int) -> TimeConstraint {
        var alternatives: [[TimeAtom]] = []
        if let from {
            alternatives.append([.difference(from: from, to: node, most: Bound(0, isStrict: true))])
        }
        if let to {
            let before = TimeAtom.difference(from: node, to: to, most: Bound(0, isStrict: true))
            alternatives.append((isCut.map { Self.truth(of: $0, isNegated: false) } ?? []) + [before])
        }
        
        return TimeConstraint(alternatives: alternatives)
    }
    
    /// Where the stay ends at or before `node`; never for one that lasts past every instant.
    func ended(by node: Int) -> TimeConstraint {
        guard let ending else { return .never }
        
        return TimeConstraint(ending.atoms + [.difference(from: node, to: ending.node, most: Bound(0))])
    }
    
    /// Where the stay begins at or after `node`; never for one that begins before every instant.
    func started(from node: Int) -> TimeConstraint {
        guard let from else { return .never }
        
        return TimeConstraint([.difference(from: from, to: node, most: Bound(0))])
    }
    
    // MARK: - Private
    private static func truth(of node: Int, isNegated: Bool) -> [TimeAtom] {
        ChoiceTable.truth(of: node, isNegated: isNegated).alternatives.first ?? []
    }
}
