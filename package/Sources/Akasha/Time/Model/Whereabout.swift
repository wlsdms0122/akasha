//
//  Whereabout.swift
//  Akasha
//

/// A stay as `located` and the `travel` check read it: one an event gives, or a **lasting** stay of a place, which its
/// `within` gives from the start of its stage, or a `location` effect for it from the end of its event. A lasting stay
/// may begin before every instant and last past every one. It lasts until another move of its stage runs, and in
/// another place only over a stage of that place, one stay for each; where two bounds may end it, or begin it, a node
/// of its own the history places lies at the one that does.
struct Whereabout: Equatable {
    // MARK: - Property
    let entity: String
    /// The reference to the entity of the entry or effect that gives it; `nil` for the stay a place's `within` gives.
    let reference: EventReference?
    /// The stage a lasting stay is of; `nil` for a stay an event gives.
    let key: StageKey?
    let place: String
    /// Its first instant; `nil` where it begins before every instant.
    let from: Int?
    /// Its last instant; `nil` where it lasts past every instant.
    let to: Int?
    /// Where given, the truth node of whether the stay ends at `to`: where it is false, it lasts past every instant.
    let isCut: Int?
    /// The `means` of the `location` effect that gives it.
    let means: CodePointString?
    let isLocation: Bool
    /// Whether the `location` effect that gives it has `way`.
    let isExplained: Bool
    /// Where a lasting stay would begin whatever its place does: the start of its stage, or its event's end.
    let start: Int?
    /// The stage of its place a lasting stay lies over; `nil` where the place exists at every instant.
    let container: StageFrame?
    /// Whether some history leaves it no instant: it would begin after it ends.
    let mayBeEmpty: Bool
    
    /// The event that gives it; `nil` for the stay a place's `within` gives.
    var event: String? {
        reference?.event
    }
    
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
        self.reference = stay.reference
        self.key = nil
        self.place = stay.place
        self.from = stay.from
        self.to = stay.to
        self.isCut = nil
        self.means = stay.means
        self.isLocation = stay.isLocation
        self.isExplained = stay.isExplained
        self.start = stay.from
        self.container = nil
        self.mayBeEmpty = false
    }
    
    /// A lasting stay of the stage `key`, given by the `location` effect `stay` or, without one, by `within`, over the
    /// stage `container` of its place, or, where it is `nil`, over every instant.
    init(
        lasting key: StageKey,
        at place: String,
        given stay: Stay?,
        start: Int?,
        over container: StageFrame? = nil,
        from: Int?,
        to: Int?,
        isCut: Int?,
        mayBeEmpty: Bool = false
    ) {
        self.entity = key.entity
        self.reference = stay?.reference
        self.key = key
        self.place = place
        self.from = from
        self.to = to
        self.isCut = isCut
        self.means = stay?.means
        self.isLocation = stay != nil
        self.isExplained = stay?.isExplained ?? false
        self.start = start
        self.container = container
        self.mayBeEmpty = mayBeEmpty
    }
    
    // MARK: - Public
    /// Where the stay holds some instant; negated, where it holds none.
    func nonempty(isNegated: Bool) -> TimeConstraint {
        guard mayBeEmpty, let from, let ending else { return isNegated ? .never : .always }
        
        let after = TimeConstraint(ending.atoms + [
            .difference(from: from, to: ending.node, most: Bound(0, isStrict: true))
        ])
        
        return isNegated ? after : after.negation()
    }
    
    /// Where the stay holds `node`, or, with a `margin`, `node` lies no further than that before or after it.
    func inside(_ node: Int, margin: Bound = Bound(0)) -> TimeConstraint {
        var atoms: [TimeAtom] = []
        if let from {
            atoms.append(.difference(from: node, to: from, most: margin))
        }
        guard let to else { return TimeConstraint(atoms) }
        
        let ending = TimeAtom.difference(from: to, to: node, most: margin)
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
    
    /// The instants the stay holds, as `inside(_:)` reads them.
    func instants() -> InstantSet {
        let lower = from.map { (node: $0, isInclusive: true) }
        let whole = TimeStretch(lower: lower, upper: nil, condition: .always)
        guard let to else { return .stretch(whole) }
        
        let ended = TimeStretch(lower: lower, upper: (node: to, isInclusive: true), condition: .always)
        guard let isCut else { return .stretch(ended) }
        
        return .any([
            .stretch(ended),
            .all([.stretch(whole), .condition(
                holds: ChoiceTable.truth(of: isCut, isNegated: true),
                fails: ChoiceTable.truth(of: isCut, isNegated: false)
            )])
        ])
    }
    
    /// The instants the stay does not hold, as `outside(_:)` reads them: those before it begins and after it ends.
    func outsideStretches() -> [TimeStretch] {
        var stretches: [TimeStretch] = []
        if let from {
            stretches.append(TimeStretch(lower: nil, upper: (node: from, isInclusive: false), condition: .always))
        }
        if let ending {
            stretches.append(TimeStretch(
                lower: (node: ending.node, isInclusive: false),
                upper: nil,
                condition: TimeConstraint(ending.atoms)
            ))
        }
        
        return stretches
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
    
    /// Whether this explained move may lie between the two stays in some history: one may be before it and the other
    /// after it. The stay it gives is after it alone; another stay is before it as a participant of its event or where
    /// it may end by the event's start, and after it where it may start from the event's end.
    func mayLie(between pair: (first: Whereabout, second: Whereabout), in history: History) -> Bool {
        guard
            let event,
            let start = history.node(of: .event(event, .start)),
            let end = history.node(of: .event(event, .end))
        else {
            return true
        }
        
        func isBefore(_ stay: Whereabout) -> Bool {
            guard stay.event != event else { return !stay.isLocation }
            
            return stay.ending.map { history.holding($0.atoms)?.mayPrecede($0.node, start) ?? false } ?? false
        }
        func isAfter(_ stay: Whereabout) -> Bool {
            stay.event == event && stay.isLocation || stay.from.map { history.mayPrecede(end, $0) } ?? false
        }
        
        return isBefore(pair.first) && isAfter(pair.second) || isBefore(pair.second) && isAfter(pair.first)
    }
    
    // MARK: - Private
    private static func truth(of node: Int, isNegated: Bool) -> [TimeAtom] {
        ChoiceTable.truth(of: node, isNegated: isNegated).formula.atoms
    }
}
