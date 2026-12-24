//
//  CodePointStringTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Code Point String Tests")
struct CodePointStringTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a composed character and its decomposed form are two strings, though Swift holds them equal", arguments: [
        ("\u{E9}", "e\u{301}"),
        ("\u{D640}", "\u{1112}\u{1169}\u{11AF}")
    ])
    func canonicallyEquivalent(composed: String, decomposed: String) {
        // Given
        let sut = CodePointString(composed)
        
        // When
        let strings: Set = [sut, CodePointString(decomposed), CodePointString(composed)]
        
        // Then
        #expect(composed == decomposed)
        #expect(sut != CodePointString(decomposed))
        #expect(strings.count == 2)
    }
    
    // MARK: - Public
    // MARK: - Private
}
