//
//  JSONEntryListTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("JSON Entry List Tests")
struct JSONEntryListTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("entries are ordered by their strings in turn, each in ascending code point order")
    func ordersByStrings() {
        // Given
        var sut = JSONEntryList()
        
        // When
        sut.append(.number(JSONNumber(1)), orderedBy: ["b", "a"])
        sut.append(.number(JSONNumber(2)), orderedBy: ["a", "\u{e9}"])
        sut.append(.number(JSONNumber(3)), orderedBy: ["a", "z"])
        
        // Then
        #expect(sut.values == [.number(JSONNumber(3)), .number(JSONNumber(2)), .number(JSONNumber(1))])
    }
    
    @Test("entries with the same strings are each kept, ordered by their compact text")
    func keepsEntriesWithTheSameStrings() {
        // Given
        var sut = JSONEntryList()
        
        // When
        sut.append(.number(JSONNumber(3)), orderedBy: ["a"])
        sut.append(.number(JSONNumber(10)), orderedBy: ["a"])
        
        // Then
        #expect(sut.values == [.number(JSONNumber(10)), .number(JSONNumber(3))])
    }
    
    @Test("equal entries are held once, and strings of other code points are not equal")
    func holdsEqualEntriesOnce() {
        // Given
        var sut = JSONEntryList()
        
        // When
        for text in ["\u{e9}", "e\u{301}", "\u{e9}"] {
            sut.append(.string(text))
        }
        
        // Then
        #expect(sut.values == [.string("e\u{301}"), .string("\u{e9}")])
    }
    
    // MARK: - Public
    // MARK: - Private
}
