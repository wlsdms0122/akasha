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
    
    @Test("what is read while recording is recorded, and what is read outside is not")
    func recordsWhatRecordsRead() {
        // Given
        let sut = ChoiceLog()
        sut.add(.text(CodePointString("made"), truth: 1), in: "br_a")
        
        // When
        sut.recording {
            sut.note(.text(CodePointString("read"), truth: 2), in: "br_b")
        }
        _ = sut.noting { sut.note(.text(CodePointString("asked"), truth: 3), in: "br_a") }
        
        // Then
        #expect(sut.recorded.map(\.choice.nodes) == [[2]])
        #expect(sut.recorded.map(\.branch) == ["br_b"])
    }
    
    @Test("a reading does not note what a scope within it reads")
    func dropsReadsOfScope() {
        // Given
        let sut = ChoiceLog()
        
        // When
        let noted = sut.noting {
            sut.note(.text(CodePointString("a"), truth: 1), in: nil)
            sut.scoped { sut.note(.text(CodePointString("b"), truth: 2), in: nil) }
        }
        
        // Then
        #expect(noted.read.map(\.choice.nodes) == [[1]])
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
