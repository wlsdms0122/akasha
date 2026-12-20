//
//  PickedStopTableTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Atoms that read a stop node no stop may belong to: as written where the stop is picked, and as they hold with the
/// node past every instant where it is not.
@Suite("Picked Stop Table Tests")
struct PickedStopTableTests {
    // MARK: - Property
    /// Node 1 is the stop node, node 2 another point, node 3 the pick: picked at 0 or below, unpicked at 1 or above.
    private static let stop = PickedStop(
        picked: .atom(.difference(from: 0, to: 3, most: Bound(0))),
        unpicked: .atom(.difference(from: 3, to: 0, most: Bound(-1)))
    )
    /// Node 4 is a second stop node, picked by node 5 as node 1 is by node 3.
    private static let otherStop = PickedStop(
        picked: .atom(.difference(from: 0, to: 5, most: Bound(0))),
        unpicked: .atom(.difference(from: 5, to: 0, most: Bound(-1)))
    )
    private static let atoms: [(TimeAtom, Bool)] = [
        (.difference(from: 2, to: 1, most: Bound(3)), false),
        (.difference(from: 1, to: 2, most: Bound(3)), true),
        (.link(link(from: 2, to: 1, baseFrom: 0, baseTo: 2, least: Bound(1), most: nil)), true),
        (.link(link(from: 2, to: 1, baseFrom: 0, baseTo: 2, least: nil, most: Bound(1))), false),
        (.link(link(from: 0, to: 2, baseFrom: 2, baseTo: 1, least: nil, most: Bound(0))), true),
        (.link(link(from: 0, to: 2, baseFrom: 2, baseTo: 1, least: Bound(0), most: nil)), false)
    ]
    /// A distance between the two stop nodes, with what it holds where only node 1 and where only node 4 is unpicked.
    private static let distances: [(TimeAtom, Bool, Bool)] = [
        (.difference(from: 4, to: 1, most: Bound(0)), false, true),
        (.difference(from: 1, to: 4, most: Bound(0)), true, false)
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an atom on a stop node holds as written where it is picked, else as past every instant", arguments: atoms)
    func readsAtomAsItsMeaningInTheHistory(atom: TimeAtom, holdsPastEveryInstant: Bool) {
        // Given
        let sut = PickedStopTable(stops: [1: Self.stop])
        
        // When
        let read = sut.reading(TimeConstraint([atom])).formula
        
        // Then
        for stopNode in -6...6 {
            let picked = [0: 0, 1: stopNode, 2: 1, 3: 0]
            let unpicked = [0: 0, 1: stopNode, 2: 1, 3: 1]
            #expect(holds(read, at: picked) == holds(.atom(atom), at: picked))
            #expect(holds(read, at: unpicked) == holdsPastEveryInstant)
        }
    }
    
    @Test("a distance between stop nodes is not known where neither is picked", arguments: distances)
    func readsDistanceBetweenUnpickedStopsAsUnknown(atom: TimeAtom, holdsPastFirst: Bool, holdsPastSecond: Bool) {
        // Given
        let sut = PickedStopTable(stops: [1: Self.stop, 4: Self.otherStop])
        
        // When
        let read = sut.reading(TimeConstraint([atom])).formula
        
        // Then
        for first in -3...3 {
            for second in -3...3 {
                let picked = placement(first, second, isFirstPicked: true, isSecondPicked: true)
                let pastFirst = placement(first, second, isFirstPicked: false, isSecondPicked: true)
                let pastSecond = placement(first, second, isFirstPicked: true, isSecondPicked: false)
                let pastBoth = placement(first, second, isFirstPicked: false, isSecondPicked: false)
                #expect(holds(read, at: picked) == holds(.atom(atom), at: picked))
                #expect(holds(read, at: pastFirst) == holdsPastFirst)
                #expect(holds(read, at: pastSecond) == holdsPastSecond)
                #expect(holds(read, at: pastBoth) == nil)
            }
        }
    }
    
    @Test("an atom that reads no picked stop node is kept as written")
    func keepsAtomOffPickedStops() {
        // Given
        let sut = PickedStopTable(stops: [1: Self.stop])
        let atom = TimeAtom.difference(from: 2, to: 0, most: Bound(3))
        
        // When
        let read = sut.reading(TimeConstraint([atom])).formula
        
        // Then
        guard case let .atom(kept) = read else {
            Issue.record("expected the atom as written")
            return
        }
        #expect(kept == atom)
    }
    
    @Test("a stop node lies at a stop where it is picked, and a node of no picked stop always")
    func givesWhereStopNodeLies() {
        // Given
        let sut = PickedStopTable(stops: [1: Self.stop])
        
        // When
        let stop = sut.lying(1).formula
        let other = sut.lying(2)
        
        // Then
        #expect(holds(stop, at: [0: 0, 3: 0]) == true)
        #expect(holds(stop, at: [0: 0, 3: 1]) == false)
        #expect(other.isAlways)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func link(
        from: Int,
        to: Int,
        baseFrom: Int,
        baseTo: Int,
        least: Bound?,
        most: Bound?
    ) -> DifferenceLink {
        let range = DistanceRange(least: least, most: most)
        
        return DifferenceLink(from: from, to: to, baseFrom: baseFrom, baseTo: baseTo, range: range)
    }
    
    /// The two stop nodes at `first` and `second`, each picked or not.
    private func placement(_ first: Int, _ second: Int, isFirstPicked: Bool, isSecondPicked: Bool) -> [Int: Int] {
        [0: 0, 1: first, 2: 1, 3: isFirstPicked ? 0 : 1, 4: second, 5: isSecondPicked ? 0 : 1]
    }
    
    /// The formula's value at the placement, `nil` where it rests on a condition the atoms cannot state.
    private func holds(_ formula: TimeFormula, at values: [Int: Int]) -> Bool? {
        switch formula {
        case let .atom(atom):
            return holds(atom, at: values)
            
        case let .conjunction(children):
            let read = children.map { holds($0, at: values) }
            
            return read.contains(false) ? false : read.contains(nil) ? nil : true
            
        case let .disjunction(children):
            let read = children.map { holds($0, at: values) }
            
            return read.contains(true) ? true : read.contains(nil) ? nil : false
        }
    }
    
    private func holds(_ atom: TimeAtom, at values: [Int: Int]) -> Bool? {
        let value = { (node: Int) in values[node] ?? 0 }
        switch atom {
        case let .difference(from, to, most):
            return isWithin(value(to) - value(from), least: nil, most: most)
            
        case let .link(link):
            let distance = value(link.to) - value(link.from) - (value(link.baseTo) - value(link.baseFrom))
            
            return isWithin(distance, least: link.range.least, most: link.range.most)
            
        case .never:
            return false
            
        case .alignment, .step, .unknown:
            return nil
        }
    }
    
    private func isWithin(_ difference: Int, least: Bound?, most: Bound?) -> Bool {
        let distance = BigInteger(difference)
        let isAboveLeast = least.map { $0.isStrict ? distance > $0.value : distance >= $0.value } ?? true
        let isBelowMost = most.map { $0.isStrict ? distance < $0.value : distance <= $0.value } ?? true
        
        return isAboveLeast && isBelowMost
    }
}
