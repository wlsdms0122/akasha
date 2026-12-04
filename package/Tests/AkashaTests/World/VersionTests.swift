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
    @Test("a text of the version grammar is a version", arguments: [
        "0.0.0",
        "0.1.0",
        "1.10.2",
        "10.0.0",
        "123.456.789"
    ])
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
        "1.0",
        "1.0.",
        ".1.0",
        "01.0.0",
        "1.00.0",
        "1.0.00",
        "1.0.0.0",
        " 1.0.0",
        "a.b.c",
        "-1.0.0",
        "+1.0.0",
        "\u{661}.0.0"
    ])
    func refusesText(text: String) {
        // Given
        let written = text
        
        // When
        let sut = Version(written)
        
        // Then
        #expect(sut == nil)
    }
    
    @Test("versions compare by major, then minor, then patch, each as a number", arguments: [
        ("0.1.0", "0.2.0"),
        ("0.9.0", "0.10.0"),
        ("9.9.9", "10.0.0"),
        ("1.99.0", "2.0.0"),
        ("0.1.0", "0.1.1"),
        ("0.1.9", "0.1.10"),
        ("0.1.99", "0.2.0"),
        ("99999999999999999999.0.0", "100000000000000000000.0.0")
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
