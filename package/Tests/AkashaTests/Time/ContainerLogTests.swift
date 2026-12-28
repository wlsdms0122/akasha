//
//  ContainerLogTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The places a `located` read asks something to be in: each once, noted where it is read, and dropped with its scope.
@Suite("Container Log Tests")
struct ContainerLogTests {
    // MARK: - Property
    private static let noon = Moment.anchor(Anchor(event: "ev_noon", point: .start))
    private static let dusk = Moment.anchor(Anchor(event: "ev_dusk", point: .start))
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a place is kept once for each time and branch, and noted where it is read again")
    func notesReadAgain() {
        // Given
        let sut = ContainerLog()
        sut.add("pl_inn", at: Self.noon, in: "br_a")
        
        // When
        let noted = sut.noting {
            sut.add("pl_inn", at: Self.noon, in: "br_a")
            sut.add("pl_inn", at: Self.dusk, in: "br_a")
            sut.add("pl_inn", at: Self.noon, in: "br_b")
            sut.add("pl_inn", at: Self.noon, in: "br_a")
        }
        
        // Then
        #expect(noted.read.map(\.moment) == [Self.noon, Self.dusk, Self.noon])
        #expect(noted.read.map(\.branch) == ["br_a", "br_a", "br_b"])
        #expect(sut.read.map(\.moment) == [Self.noon, Self.dusk, Self.noon])
    }
    
    @Test("a scope drops the places it adds and keeps those added before")
    func dropsScope() {
        // Given
        let sut = ContainerLog()
        sut.add("pl_inn", at: Self.noon, in: nil)
        
        // When
        let inside = sut.scoped {
            sut.add("pl_mill", at: Self.noon, in: nil)
            
            return sut.read.map(\.place)
        }
        
        // Then
        #expect(inside == ["pl_inn", "pl_mill"])
        #expect(sut.read.map(\.place) == ["pl_inn"])
    }
    
    // MARK: - Public
    // MARK: - Private
}
