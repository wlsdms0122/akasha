//
//  CellSetTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The operations of a set of cells, held to those of sets of numbers over a few cells.
@Suite("Cell Set Tests")
struct CellSetTests {
    // MARK: - Property
    private static let cells = -3...3
    /// Every set of the cells, by the bits of a number.
    private static let masks = 0..<(1 << cells.count)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a set holds the cells given in any order as disjoint intervals with a cell in none between each two")
    func joinsIntervals() {
        // Given
        let intervals = [(4, 6), (nil, -9), (0, 1), (2, 2), (-9, -7)].map { least, most in
            CellInterval(least: least.map { BigInteger($0) }, most: BigInteger(most))
        }
        
        // When
        let sut = CellSet(intervals: intervals)
        
        // Then
        #expect(sut.intervals == [
            CellInterval(least: nil, most: -7),
            CellInterval(least: 0, most: 2),
            CellInterval(least: 4, most: 6)
        ])
        #expect(sut.hull == CellInterval(least: nil, most: 6))
    }
    
    @Test("the union, the difference and the intersection of two sets hold the cells those of sets of numbers do")
    func matchesSets() {
        // Given
        var wrong = 0
        
        // When
        for first in Self.masks {
            for second in Self.masks {
                let (sut, other) = (set(first), set(second))
                if sut.union(other) != set(first | second)
                    || sut.subtracting(other) != set(first & ~second)
                    || sut.intersection(other) != set(first & second) {
                    wrong += 1
                }
            }
        }
        
        // Then
        #expect(wrong == 0)
    }
    
    @Test("a set taken from one without ends leaves both unbounded sides")
    func keepsUnboundedSides() {
        // Given
        let sut = CellSet([DistanceRange(least: nil, most: nil)])
        
        // When
        let rest = sut.subtracting(set(0b1))
        
        // Then
        #expect(rest.intervals == [CellInterval(least: nil, most: -4), CellInterval(least: -2, most: nil)])
        #expect(sut.intersection(rest) == rest)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func set(_ mask: Int) -> CellSet {
        CellSet(intervals: Self.cells.enumerated().filter { mask & (1 << $0.offset) != 0 }.map { _, cell in
            CellInterval(least: BigInteger(cell), most: BigInteger(cell))
        })
    }
}
