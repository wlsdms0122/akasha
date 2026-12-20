//
//  ChoiceAgendaTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How a search's agenda tells which choices read a cell changed since their last check, takes back the choices
/// tracked under a branch, and leaves the search finding what checking every choice finds.
@Suite("Choice Agenda Tests")
struct ChoiceAgendaTests {
    // MARK: - Property
    private static let seeds: [UInt64] = [1, 7, 42, 99, 2026, 31_337, 65_521, 8_675_309]
    /// Node 2 lies at most five after node 1, or at least one before it: its checks read cells (1, 2) and (2, 1).
    private static let between = SearchChoice(
        [
            .atom(.difference(from: 1, to: 2, most: Bound(5))),
            .atom(.difference(from: 2, to: 1, most: Bound(-1)))
        ],
        isDefinition: false
    )
    /// Node 3 lies at most four after node 0, or node 0 at most four after it: its checks read cells (0, 3) and (3, 0).
    private static let near = SearchChoice(
        [
            .atom(.difference(from: 0, to: 3, most: Bound(4))),
            .atom(.difference(from: 3, to: 0, most: Bound(4)))
        ],
        isDefinition: false
    )
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a choice that reads no changed cell is not checked again, and its check would keep it as it is")
    func keepsUnreadChoice() {
        // Given
        var matrix = DistanceMatrix(count: 4)
        matrix.record()
        var sut = ChoiceAgenda()
        sut.startScan(since: nil, in: matrix)
        let number = sut.track(Self.between, isDropped: true, in: matrix)
        let checked = matrix.mark
        let before = Self.verdict(of: Self.between, in: matrix)
        
        // When
        _ = matrix.tighten(from: 0, to: 3, Bound(10))
        sut.startScan(since: checked, in: matrix)
        
        // Then
        #expect(matrix.mark > checked)
        #expect(!sut.isChanged(number))
        #expect(Self.verdict(of: Self.between, in: matrix) == before)
    }
    
    @Test("a choice that reads a changed cell is checked again")
    func checksReadChoice() {
        // Given
        var matrix = DistanceMatrix(count: 4)
        matrix.record()
        var sut = ChoiceAgenda()
        sut.startScan(since: nil, in: matrix)
        let number = sut.track(Self.between, isDropped: false, in: matrix)
        let checked = matrix.mark
        
        // When
        _ = matrix.tighten(from: 2, to: 1, Bound(-6))
        sut.startScan(since: checked, in: matrix)
        
        // Then
        #expect(sut.isChanged(number))
        #expect(Self.verdict(of: Self.between, in: matrix) == [false, true, false, true])
    }
    
    @Test("undoing a branch takes back the choices tracked under it and the changes it made")
    func undoesBranch() {
        // Given
        var matrix = DistanceMatrix(count: 4)
        matrix.record()
        var sut = ChoiceAgenda()
        sut.startScan(since: nil, in: matrix)
        let kept = sut.track(Self.between, isDropped: false, in: matrix)
        let mark = (network: matrix.mark, agenda: sut.mark)
        _ = matrix.tighten(from: 2, to: 1, Bound(-6))
        let branched = sut.track(Self.near, isDropped: false, in: matrix)
        
        // When
        matrix.undo(to: mark.network)
        sut.undo(to: mark.agenda)
        let retracked = sut.track(Self.between, isDropped: false, in: matrix)
        _ = matrix.tighten(from: 0, to: 3, Bound(10))
        sut.startScan(since: mark.network, in: matrix)
        
        // Then
        #expect(retracked == branched)
        #expect(!sut.isChanged(kept))
        #expect(!sut.isChanged(retracked))
    }
    
    @Test("a search finds the networks and makes the visits that checking every choice does", arguments: seeds)
    func searchesAsCheckingEvery(seed: UInt64) throws {
        // Given
        let sut = Self.constraints(seed: seed)
        
        // When
        let checked = Self.searched(sut, checkingEvery: false)
        let every = Self.searched(sut, checkingEvery: true)
        
        // Then
        #expect(checked.outcome == every.outcome)
        #expect(checked.visits == every.visits)
        #expect(checked.found == every.found)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Whether each child of the choice is allowed, then whether each is met.
    private static func verdict(of choice: SearchChoice, in matrix: DistanceMatrix) -> [Bool] {
        choice.disjuncts.map { ComponentNetwork.isAllowed($0, in: matrix) }
            + choice.disjuncts.map { ComponentNetwork.isMet($0, in: matrix) }
    }
    
    /// Nodes 1 to 5 within forty of node 0 and chained into one component, node 6 defined by a choice, and choices
    /// between differences, pairs of differences, and links, drawn from the seed.
    private static func constraints(seed: UInt64) -> [TimeConstraint] {
        var state = seed
        func next(below limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            
            return Int(state >> 33) % limit
        }
        func difference() -> TimeAtom {
            let from = next(below: 6)
            let to = 1 + (from + next(below: 5)) % 5
            
            let most = Bound(BigInteger(next(below: 31) - 15), isStrict: next(below: 4) == 0)
            
            return .difference(from: from, to: to, most: most)
        }
        
        var constraints = (1..<6).map { node in
            TimeConstraint([
                .difference(from: 0, to: node, most: Bound(40)),
                .difference(from: node, to: 0, most: Bound(0)),
                .difference(from: node, to: node % 5 + 1, most: Bound(30))
            ])
        }
        for _ in 0..<7 {
            constraints.append(TimeConstraint(alternatives: (0..<(2 + next(below: 2))).map { _ in
                switch next(below: 4) {
                case 0:
                    return [difference(), difference()]
                    
                case 1:
                    let least = BigInteger(next(below: 7) - 3)
                    let range = DistanceRange(least: Bound(least), most: Bound(least + BigInteger(next(below: 4))))
                    
                    return [.link(DifferenceLink(from: 1, to: 2, baseFrom: 3, baseTo: 4, range: range))]
                    
                default:
                    return [difference()]
                }
            }))
        }
        let value = BigInteger(next(below: 20))
        constraints.append(TimeConstraint(
            formula: .disjunction([
                .conjunction([
                    .atom(.difference(from: 0, to: 6, most: Bound(value))),
                    .atom(.difference(from: 6, to: 0, most: Bound(-value)))
                ]),
                .atom(.difference(from: 6, to: 1 + next(below: 5), most: Bound(BigInteger(next(below: 11) - 5))))
            ]),
            defined: [6]
        ))
        
        return constraints
    }
    
    /// The outcome of the witness search, the visits of it and of the solution search, each the fewest the search
    /// needs not to stop, and the bounds of each solution found.
    private static func searched(
        _ constraints: [TimeConstraint],
        checkingEvery: Bool
    ) -> (outcome: SearchOutcome, visits: [Int], found: [[Bound?]]?) {
        ChoiceAgenda.$checksEveryChoice.withValue(checkingEvery) {
            let network = { TimeNetwork(nodeCount: 7, constraints: constraints) }
            let outcome = network().outcome
            let visits = [true, false].map { isWitness in
                (1...).first { limit in
                    let limits = ResourceLimits([.visits: limit])
                    ResourceLimits.$current.withValue(limits) {
                        _ = isWitness ? network().outcome : network().searched().outcome
                    }
                    
                    return !limits.reached.contains(.visits)
                } ?? 0
            }
            let found = network().exhaustiveSolutions()?.found(over: Array(0..<7))?.map { matrix in
                (0..<7).flatMap { from in (0..<7).map { to in matrix.most(from: from, to: to) } }
            }
            
            return (outcome: outcome, visits: visits, found: found)
        }
    }
}
