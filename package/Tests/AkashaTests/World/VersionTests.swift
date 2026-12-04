//
//  VersionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Version Tests")
struct VersionTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a text of the version grammar is a version", arguments: ["0.0", "0.1", "1.10", "10.0", "123.456"])
    func acceptsVersion(text: String) {
        // Given
        let written = text
        
        // When
        let sut = Version(written)
        
        // Then
        #expect(sut?.text == written)
    }
    
    @Test("a text outside the version grammar is not a version", arguments: [
        "",
        "1",
        "1.",
        ".1",
        "01.0",
        "1.00",
        "1.0.0",
        " 1.0",
        "a.b",
        "-1.0",
        "+1.0",
        "\u{661}.0"
    ])
    func refusesText(text: String) {
        // Given
        let written = text
        
        // When
        let sut = Version(written)
        
        // Then
        #expect(sut == nil)
    }
    
    @Test("versions compare by major, then minor, each as a number", arguments: [
        ("0.1", "0.2"),
        ("0.9", "0.10"),
        ("9.9", "10.0"),
        ("1.99", "2.0"),
        ("99999999999999999999.0", "100000000000000000000.0")
    ])
    func comparesVersions(earlier: String, later: String) throws {
        // Given
        let sut = try #require(Version(earlier))
        
        // When
        let other = try #require(Version(later))
        
        // Then
        #expect(sut < other)
        #expect(!(other < sut))
    }
    
    // MARK: - Public
    // MARK: - Private
}
