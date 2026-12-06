//
//  ShapeReasonTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Shape Reason Tests")
struct ShapeReasonTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a reason writes branch only in a world with branches, null where it names none")
    func writesBranchInBranchedWorld() {
        // Given
        let sut = ShapeReason(file: nil, field: "", problem: .form)
        let counted = ShapeReason(id: "ev_a", file: nil, field: "/effects/0", problem: .count, branch: .named("br_a"))
        
        // When
        let written = sut.inBranchedWorld()
        
        // Then
        #expect(sut.members.map(\.name) == ["op", "id", "file", "field", "problem"])
        #expect(written.members.last == JSONMember(name: "branch", value: .null))
        #expect(counted.inBranchedWorld().members.last == JSONMember(name: "branch", value: .string("br_a")))
    }
    
    // MARK: - Public
    // MARK: - Private
}
