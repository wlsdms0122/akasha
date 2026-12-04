//
//  RecordIDTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Record ID Tests")
struct RecordIDTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("an id of the grammar is an id", arguments: [
        "a",
        "orban",
        "a-b_c9",
        "com0",
        "com10",
        "console",
        "nul-1",
        "a" + String(repeating: "z", count: 199)
    ])
    func acceptsID(text: String) {
        // Given
        let written = text
        
        // When
        let sut = RecordID(written)
        
        // Then
        #expect(sut?.text == written)
    }
    
    @Test("a text outside the grammar, a Windows device name or one longer than 200 is not an id", arguments: [
        "",
        "A",
        "Orban",
        "1a",
        "_a",
        "-a",
        "a b",
        "a.b",
        "a/b",
        "\u{E9}t\u{E9}",
        "con",
        "prn",
        "aux",
        "nul",
        "com1",
        "com9",
        "lpt1",
        "lpt9",
        "a" + String(repeating: "z", count: 200)
    ])
    func refusesText(text: String) {
        // Given
        let written = text
        
        // When
        let sut = RecordID(written)
        
        // Then
        #expect(sut == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
}
