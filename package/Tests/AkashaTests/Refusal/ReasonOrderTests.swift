//
//  ReasonOrderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Reason Order Tests")
struct ReasonOrderTests {
    // MARK: - Property
    private let sut = ReasonOrder()
    private let parser = JSONParser()
    
    /// Each case is two values, the first before the second.
    private static let ordered: [(String, String)] = [
        ("null", "0"),
        ("null", #""""#),
        ("9", "1e1"),
        ("-10", "-2"),
        ("-0.5", "0"),
        ("0.25", "0.5"),
        ("1.2", "1.23"),
        ("-1.23", "-1.2"),
        (#""z""#, #""é""#),
        (#""a""#, #""ab""#),
        ("[1, 2]", "[1, 3]"),
        ("[1]", "[1, null]"),
        ("[null, 5]", "[1, 0]")
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("null comes first, a number goes by value, a string by code point, an array by element", arguments: ordered)
    func ordersValues(first: String, second: String) throws {
        // Given
        let left = try parser.parse(first)
        let right = try parser.parse(second)
        
        // When
        let forward = sut.precedes(left, right)
        let backward = sut.precedes(right, left)
        
        // Then
        #expect(forward)
        #expect(!backward)
    }
    
    @Test("numbers of one value written differently are in no order")
    func leavesEqualNumbersUnordered() throws {
        // Given
        let left = try parser.parse("1.50")
        let right = try parser.parse("15e-1")
        
        // When
        let forward = sut.precedes(left, right)
        let backward = sut.precedes(right, left)
        
        // Then
        #expect(!forward)
        #expect(!backward)
    }
    
    // MARK: - Public
    // MARK: - Private
}
