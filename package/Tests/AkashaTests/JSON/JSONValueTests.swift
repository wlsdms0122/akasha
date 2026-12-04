//
//  JSONValueTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("JSON Value Tests")
struct JSONValueTests {
    // MARK: - Property
    private let parser = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("two values are equal after parsing", arguments: [
        ("1", "1.0"),
        ("1", "1e0"),
        ("100", "1E2"),
        ("0.5", "5e-1"),
        ("0", "-0"),
        ("-0.0", "0e10"),
        ("\"\\u00e9\"", "\"\u{E9}\""),
        ("{\"a\": 1, \"b\": 2}", "{\"b\": 2.0, \"a\": 1}"),
        ("[1, [true]]", "[1.0, [true]]")
    ])
    func equalAfterParsing(left: String, right: String) throws {
        // Given
        let sut = try parser.parse(left)
        
        // When
        let other = try parser.parse(right)
        
        // Then
        #expect(sut == other)
    }
    
    @Test("two values differ by type, code point, order of elements or members held", arguments: [
        ("1", "\"1\""),
        ("null", "false"),
        ("[]", "{}"),
        ("0", "false"),
        ("\"\u{E9}\"", "\"e\u{301}\""),
        ("[1, 2]", "[2, 1]"),
        ("{\"a\": 1}", "{\"a\": 1, \"b\": null}"),
        ("{\"a\": 1}", "{\"A\": 1}"),
        ("1", "-1"),
        ("0.1", "0.10000000000000001")
    ])
    func differ(left: String, right: String) throws {
        // Given
        let sut = try parser.parse(left)
        
        // When
        let other = try parser.parse(right)
        
        // Then
        #expect(sut != other)
    }
    
    // MARK: - Public
    // MARK: - Private
}
