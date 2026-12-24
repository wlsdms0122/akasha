//
//  DistanceMatrixTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How a matrix closes paths through each new bound, and takes back recorded changes.
@Suite("Distance Matrix Tests")
struct DistanceMatrixTests {
    // MARK: - Property
    private static let count = 7
    /// Seeds of the bounds a test tightens by.
    private static let seeds: [UInt64] = [1, 7, 42, 99, 2026]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("each tightening leaves the tightest bound over every path, as closing all at once does", arguments: seeds)
    func closesEveryPath(seed: UInt64) {
        // Given
        var sut = DistanceMatrix(count: Self.count)
        var reference = Self.unbounded()
        var state = seed
        func next(below limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            
            return Int(state >> 33) % limit
        }
        
        for _ in 0..<60 {
            let from = next(below: Self.count)
            let to = next(below: Self.count)
            let bound = Bound(BigInteger(next(below: 40) - 4), isStrict: next(below: 2) == 0)
            guard from != to else { continue }
            
            // When
            let tightening = sut.tighten(from: from, to: to, bound)
            reference = Self.closed(reference, adding: (from: from, to: to, bound: bound))
            
            // Then
            let isSatisfiable = (0..<Self.count).allSatisfy { reference[$0][$0]?.isSatisfiable ?? true }
            guard isSatisfiable else {
                #expect(tightening == .emptied)
                return
            }
            
            #expect(tightening != .emptied)
            #expect(Self.bounds(of: sut) == reference.flatMap { $0 })
        }
    }
    
    @Test("bounds closed at once give what each closed after the last does, past Int's range too", arguments: seeds)
    func closesAtOnce(seed: UInt64) {
        // Given
        var generator = SeededGenerator(seed: seed)
        let scales = [BigInteger(1), BigInteger(1 << 61)]
        let systems = (0..<60).map { index in
            (0..<Int.random(in: 6...14, using: &generator)).map { _ in
                (
                    from: Int.random(in: 0..<7, using: &generator),
                    to: Int.random(in: 0..<7, using: &generator),
                    most: Bound(
                        BigInteger(Int.random(in: -4...12, using: &generator)) * scales[index % 2],
                        isStrict: Bool.random(using: &generator)
                    ),
                    levels: DecisionLevels(Int.random(in: 0..<8, using: &generator))
                )
            }
        }
        
        // When
        var misread: [Int] = []
        var emptied = 0
        for (index, system) in systems.enumerated() {
            var sut = DistanceMatrix(count: 7)
            for (from, to, most, _) in system.prefix(4) where most.isSatisfiable {
                _ = sut.tighten(from: from, to: to, most)
            }
            sut.record()
            var other = sut
            let isEmptied = sut.tighten(Array(system.dropFirst(4))) == .emptied
            let isOtherEmptied = system.dropFirst(4).contains { from, to, most, _ in
                other.tighten(from: from, to: to, most) == .emptied
            }
            emptied += isEmptied ? 1 : 0
            if isEmptied != isOtherEmptied || !isEmptied && sut != other {
                misread.append(index)
            }
        }
        
        // Then
        #expect(misread.isEmpty, "\(misread)")
        #expect(emptied > 5 && emptied < 55, "\(emptied) of 60 emptied")
    }
    
    @Test("undoing takes back every change recorded since the mark")
    func undoesRecordedChanges() {
        // Given
        var sut = DistanceMatrix(count: 4)
        _ = sut.tighten(from: 0, to: 1, Bound(5))
        sut.record()
        let mark = sut.mark
        let before = Self.bounds(of: sut)
        
        // When
        _ = sut.tighten(from: 1, to: 2, Bound(3, isStrict: true))
        _ = sut.tighten(from: 2, to: 3, Bound(-1))
        _ = sut.tighten(from: 3, to: 0, Bound(-2))
        let changed = Self.bounds(of: sut)
        sut.undo(to: mark)
        
        // Then
        #expect(changed != before)
        #expect(Self.bounds(of: sut) == before)
    }
    
    @Test("undoing takes back bounds past Int's range, whether a cell was past it before or after the change")
    func undoesLargeBounds() {
        // Given
        let half = BigInteger(1 << 62)
        var sut = DistanceMatrix(count: 4)
        _ = sut.tighten(from: 0, to: 1, Bound(half * 4))
        _ = sut.tighten(from: 1, to: 2, Bound(half * 4, isStrict: true))
        sut.record()
        let start = sut
        
        // When
        _ = sut.tighten(from: 2, to: 3, Bound(half * 4))
        let mark = sut.mark
        let marked = Self.bounds(of: sut)
        _ = sut.tighten(from: 0, to: 1, Bound(half * 3))
        _ = sut.tighten(from: 0, to: 2, Bound(7))
        _ = sut.tighten(from: 1, to: 2, Bound(half * 2))
        let changed = Self.bounds(of: sut)
        sut.undo(to: mark)
        let undone = Self.bounds(of: sut)
        sut.undo(to: start.mark)
        
        // Then
        #expect(changed != marked)
        #expect(undone == marked)
        #expect(sut == start)
    }
    
    @Test("a bound is derived from the branches of each bound on the path that gives it, until they are undone")
    func derivesFromPath() {
        // Given
        var sut = DistanceMatrix(count: 4)
        _ = sut.tighten(from: 0, to: 1, Bound(5))
        sut.record()
        
        // When
        _ = sut.tighten(from: 1, to: 2, Bound(3), derivedFrom: DecisionLevels(0))
        let mark = sut.mark
        _ = sut.tighten(from: 2, to: 3, Bound(-1), derivedFrom: DecisionLevels(1))
        let path = sut.levels(from: 0, to: 3)
        let emptied = sut.tighten(from: 3, to: 1, Bound(-3), derivedFrom: DecisionLevels(2))
        let cycle = sut.levels(from: 3, to: 3)
        sut.undo(to: mark)
        
        // Then
        #expect(path == DecisionLevels(0).union(DecisionLevels(1)))
        #expect(emptied == .emptied)
        #expect(cycle == path.union(DecisionLevels(2)))
        #expect(sut.levels(from: 0, to: 1) == .none)
        #expect(sut.levels(from: 0, to: 2) == DecisionLevels(0))
        #expect(sut.levels(from: 0, to: 3) == .none)
    }
    
    @Test("the cells changed since recording began, made over the start, give the same bounds")
    func appliesChangedCells() {
        // Given
        var sut = DistanceMatrix(count: 4)
        _ = sut.tighten(from: 0, to: 1, Bound(5))
        sut.record()
        let start = sut.unrecorded
        _ = sut.tighten(from: 1, to: 2, Bound(3, isStrict: true))
        _ = sut.tighten(from: 2, to: 3, Bound(-1))
        _ = sut.tighten(from: 1, to: 2, Bound(2))
        
        // When
        let changes = sut.changedCells
        let applied = changes.map { start.applying($0) }
        
        // Then
        #expect(changes.map { $0.indices == $0.indices.sorted() && Set($0.indices).count == $0.indices.count } == true)
        #expect(applied.map(Self.bounds(of:)) == Self.bounds(of: sut))
        #expect(applied.map(Self.bounds(of:)) != Self.bounds(of: start))
        #expect(changes.map { sut.isBounding(Array(0..<4), as: $0, over: start) } == true)
        #expect(changes.map { start.isBounding(Array(0..<4), as: $0, over: start) } == false)
        #expect(changes.map { start.isBounding([0, 1], as: $0, over: start) } == true)
    }
    
    @Test("an owned copy holds the same bounds in released storage, each added node bounded from no other")
    func ownsReleasedStorage() {
        // Given
        var released = DistanceMatrix(count: 6)
        _ = released.tighten(from: 0, to: 5, Bound(-3))
        released.release()
        var sut = DistanceMatrix(count: 3)
        _ = sut.tighten(from: 0, to: 1, Bound(2, isStrict: true))
        _ = sut.tighten(from: 1, to: 2, Bound(4))
        
        // When
        let owned = sut.owned(growingBy: 2)
        
        // Then
        #expect(owned.count == 5)
        for from in 0..<5 {
            for to in 0..<5 {
                let expected = from < 3 && to < 3 ? sut.most(from: from, to: to) : from == to ? Bound(0) : nil
                #expect(owned.most(from: from, to: to) == expected)
            }
        }
    }
    
    @Test("bounds whose sums pass Int's range are closed exactly over every path")
    func closesLargeBounds() {
        // Given
        var sut = DistanceMatrix(count: 4)
        
        // When
        _ = sut.tighten(from: 0, to: 1, Bound(BigInteger(1 << 62)))
        _ = sut.tighten(from: 1, to: 2, Bound(BigInteger(1 << 61)))
        _ = sut.tighten(from: 2, to: 3, Bound(BigInteger(1 << 61)))
        
        // Then
        #expect(sut.most(from: 0, to: 2) == Bound(BigInteger((1 << 62) + (1 << 61))))
        #expect(sut.most(from: 1, to: 3) == Bound(BigInteger(1 << 62)))
        #expect(sut.most(from: 0, to: 3) == Bound(BigInteger(1 << 62) * 2))
    }
    
    @Test("two differences each allowed alone are not allowed together where they close a negative cycle")
    func rulesOutPairedCycle() {
        // Given
        var sut = DistanceMatrix(count: 4)
        _ = sut.tighten(from: 2, to: 3, Bound(0))
        let first = (from: 3, to: 1, most: Bound(-1))
        let second = (from: 1, to: 2, most: Bound(0))
        
        // When
        let alone = [first, second].map { sut.allows(from: $0.from, to: $0.to, $0.most) }
        let together = sut.allows(first, and: second)
        
        // Then
        #expect(alone == [true, true])
        #expect(!together)
    }
    
    @Test("two differences closing a cycle of length zero are allowed together unless a bound in it is strict")
    func allowsZeroCycle() {
        // Given
        var sut = DistanceMatrix(count: 4)
        _ = sut.tighten(from: 2, to: 3, Bound(0))
        let first = (from: 3, to: 1, most: Bound(-1))
        
        // When
        let loose = sut.allows(first, and: (from: 1, to: 2, most: Bound(1)))
        let strict = sut.allows(first, and: (from: 1, to: 2, most: Bound(1, isStrict: true)))
        
        // Then
        #expect(loose)
        #expect(!strict)
    }
    
    @Test("two differences are allowed together exactly where tightening by one allows the other", arguments: seeds)
    func pairMatchesTightening(seed: UInt64) {
        // Given
        var sut = DistanceMatrix(count: Self.count)
        var state = seed
        func next(below limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            
            return Int(state >> 33) % limit
        }
        func difference() -> (from: Int, to: Int, most: Bound) {
            (from: next(below: Self.count), to: next(below: Self.count), most: Bound(BigInteger(next(below: 40) - 20)))
        }
        
        for _ in 0..<12 {
            let bound = difference()
            var tightened = sut
            guard tightened.tighten(from: bound.from, to: bound.to, bound.most) != .emptied else { continue }
            
            sut = tightened
        }
        
        for _ in 0..<200 {
            let first = difference()
            let second = difference()
            var tightened = sut
            guard
                sut.allows(from: first.from, to: first.to, first.most),
                sut.allows(from: second.from, to: second.to, second.most),
                tightened.tighten(from: first.from, to: first.to, first.most) != .emptied
            else {
                continue
            }
            
            // When
            let together = sut.allows(first, and: second)
            
            // Then
            #expect(together == tightened.allows(from: second.from, to: second.to, second.most))
        }
    }
    
    @Test("bounds projected onto some nodes and bordered with others are those projected onto both")
    func bordersAsProjecting() {
        // Given
        var sut = DistanceMatrix(count: 5)
        let wide = BigInteger(Int.max) * 4
        let bounds: [(Int, Int, BigInteger)] = [(0, 1, 7), (1, 3, wide), (3, 4, -2), (4, 2, 5), (2, 0, 0)]
        for (from, to, most) in bounds {
            _ = sut.tighten(from: from, to: to, Bound(most, isStrict: from == 3))
        }
        
        // When
        let bordered = sut.projected(onto: [0, 3]).bordered(by: sut.border(of: [1, 2], around: [0, 3]))
        
        // Then
        #expect(bordered == sut.projected(onto: [0, 3, 1, 2]))
        #expect(bordered.most(from: 2, to: 1) == Bound(wide))
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func unbounded() -> [[Bound?]] {
        (0..<count).map { row in (0..<count).map { $0 == row ? Bound(0) : nil } }
    }
    
    private static func bounds(of matrix: DistanceMatrix) -> [Bound?] {
        (0..<matrix.count).flatMap { from in (0..<matrix.count).map { matrix.most(from: from, to: $0) } }
    }
    
    /// The bounds with one more, closed over every path through every node.
    private static func closed(_ bounds: [[Bound?]], adding added: (from: Int, to: Int, bound: Bound)) -> [[Bound?]] {
        var bounds = bounds
        if added.bound.isTighter(than: bounds[added.from][added.to]) {
            bounds[added.from][added.to] = added.bound
        }
        for middle in 0..<count {
            for first in 0..<count {
                for last in 0..<count {
                    guard let head = bounds[first][middle], let tail = bounds[middle][last] else { continue }
                    
                    let path = head.adding(tail)
                    guard path.isTighter(than: bounds[first][last]) else { continue }
                    
                    bounds[first][last] = path
                }
            }
        }
        
        return bounds
    }
}
