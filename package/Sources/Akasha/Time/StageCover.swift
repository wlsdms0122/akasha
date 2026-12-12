//
//  StageCover.swift
//  Akasha
//

/// Where the stages of a place together hold every instant some intervals share, the stages taken in no order. Stages
/// are closed, so an instant of the shared span that none holds lies just past the span's first instant or a stop
/// inside it: the span is covered where a stage holds its first instant and a stage holds each stop inside it and
/// lasts past it. Each is a disjunction over the nodes the stages and intervals have; one stage gives its holding.
struct StageCover {
    // MARK: - Property
    private let frames: [StageFrame]
    
    // MARK: - Initializer
    init(frames: [StageFrame]) {
        self.frames = frames
    }
    
    // MARK: - Public
    /// The constraints that the stages hold every instant the intervals share, where those instants are not empty:
    /// none where a stage holds every instant, at most one for each stage and one more. The span runs from the
    /// latest `from` to the earliest ending whose atoms hold; a `nil` side reaches without end.
    func constraints(over intervals: [StayInterval]) -> [TimeConstraint] {
        guard !frames.contains(where: { $0.start == nil && $0.stop == nil }) else { return [] }
        
        let starts = intervals.compactMap(\.from)
        let endings = intervals.compactMap(\.ending)
        guard frames.count > 1 else {
            return [TimeConstraint(alternatives: frames.flatMap { frame in
                starts.flatMap { start in
                    endings.map { ending in ending.atoms + holding(frame, from: start, to: ending.node) }
                }
            })]
        }
        
        var constraints = [first(starts)]
        for (index, frame) in frames.enumerated() {
            guard let stop = frame.stop else { continue }
            
            constraints.append(passing(stop, of: index, starts: starts, endings: endings))
        }
        
        return constraints
    }
    
    // MARK: - Private
    /// A stage holds the span's first instant, the latest start: it starts by one of them and stops after each.
    private func first(_ starts: [Int]) -> TimeConstraint {
        TimeConstraint(alternatives: frames.flatMap { frame -> [[TimeAtom]] in
            let reaching = frame.stop.map { stop in
                starts.map { TimeAtom.difference(from: stop, to: $0, most: Bound(0)) }
            } ?? []
            guard let start = frame.start else { return [reaching] }
            
            return starts.map { [.difference(from: $0, to: start, most: Bound(0))] + reaching }
        })
    }
    
    /// The stop of the stage at `index` is not inside the span, before its first instant or at or after its last, or
    /// another stage holds the stop and stops after it.
    private func passing(_ stop: Int, of index: Int, starts: [Int], endings: [StayEnding]) -> TimeConstraint {
        var alternatives = starts.map { [TimeAtom.difference(from: $0, to: stop, most: Bound(0, isStrict: true))] }
        alternatives += endings.map { $0.atoms + [.difference(from: stop, to: $0.node, most: Bound(0))] }
        for (other, frame) in frames.enumerated() where other != index {
            var atoms: [TimeAtom] = []
            if let start = frame.start {
                atoms.append(.difference(from: stop, to: start, most: Bound(0)))
            }
            if let later = frame.stop {
                atoms.append(.difference(from: later, to: stop, most: Bound(0, isStrict: true)))
            }
            alternatives.append(atoms)
        }
        
        return TimeConstraint(alternatives: alternatives)
    }
    
    /// The stage holds `from` to `to`: `from` not before its start, `to` not after its stop.
    private func holding(_ frame: StageFrame, from: Int, to: Int) -> [TimeAtom] {
        var atoms: [TimeAtom] = []
        if let start = frame.start {
            atoms.append(.difference(from: from, to: start, most: Bound(0)))
        }
        if let stop = frame.stop {
            atoms.append(.difference(from: stop, to: to, most: Bound(0)))
        }
        
        return atoms
    }
}
