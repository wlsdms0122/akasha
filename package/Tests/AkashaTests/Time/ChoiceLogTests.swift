//
//  ChoiceLogTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The choices made for what no record reads: each made once, noted where it is read, and dropped with its scope.
@Suite("Choice Log Tests")
struct ChoiceLogTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a choice read again is the one made, noted once with the branch it is read in")
    func readsOnce() {
        // Given
        let sut = ChoiceLog()
        sut.add(.text(CodePointString("a"), truth: 1), in: "br_a")
        
        // When
        let noted = sut.noting {
            sut.add(.text(CodePointString("b"), truth: 2), in: "br_b")
            sut.note(.text(CodePointString("c"), truth: 3), in: "br_a")
            sut.note(.text(CodePointString("c"), truth: 3), in: "br_b")
            
            return ["b", "a", "b"].map { node(of: $0, in: sut) }
        }
        
        // Then
        #expect(noted.result == [2, 1, 2])
        #expect(noted.read.map(\.choice.nodes) == [[2], [3], [1]])
        #expect(noted.read.map(\.branch) == ["br_b", "br_a", "br_a"])
    }
    
    @Test("a scope drops the choices it makes and keeps those made before")
    func dropsScope() {
        // Given
        let sut = ChoiceLog()
        sut.add(.text(CodePointString("a"), truth: 1), in: nil)
        
        // When
        let inside = sut.scoped {
            sut.add(.text(CodePointString("b"), truth: 2), in: nil)
            
            return node(of: "b", in: sut)
        }
        
        // Then
        #expect(inside == 2)
        #expect(node(of: "a", in: sut) == 1)
        #expect(node(of: "b", in: sut) == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func node(of text: String, in log: ChoiceLog) -> Int? {
        log.first { _, choice in
            guard case let .text(other, truth) = choice, other.text == text else { return nil }
            
            return truth
        }
    }
}
