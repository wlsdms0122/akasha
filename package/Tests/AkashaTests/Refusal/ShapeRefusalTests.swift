//
//  ShapeRefusalTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Shape Refusal Tests")
struct ShapeRefusalTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("reasons are ordered by op, id, file, field and problem, null first and strings by code point")
    func ordersReasons() {
        // Given
        let reasons = [
            ShapeReason(operation: 1, id: nil, file: nil, field: "", problem: .form),
            ShapeReason(file: "records/b", field: "/id", problem: .form),
            ShapeReason(file: "log", field: "/batch", problem: .form),
            ShapeReason(file: "log", field: nil, problem: .missing),
            ShapeReason(file: "akasha", field: "", problem: .missing),
            ShapeReason(file: "akasha", field: "", problem: .form),
            ShapeReason(file: "\u{E9}", field: "", problem: .form),
            ShapeReason(file: "z", field: "", problem: .form),
            ShapeReason(operation: 0, id: "a", file: nil, field: "", problem: .form),
            ShapeReason(operation: 0, id: nil, file: nil, field: "", problem: .form)
        ]
        
        // When
        let sut = ShapeRefusal(reasons: reasons)
        
        // Then
        #expect(sut.reasons == [
            ShapeReason(file: "akasha", field: "", problem: .form),
            ShapeReason(file: "akasha", field: "", problem: .missing),
            ShapeReason(file: "log", field: nil, problem: .missing),
            ShapeReason(file: "log", field: "/batch", problem: .form),
            ShapeReason(file: "records/b", field: "/id", problem: .form),
            ShapeReason(file: "z", field: "", problem: .form),
            ShapeReason(file: "\u{E9}", field: "", problem: .form),
            ShapeReason(operation: 0, id: nil, file: nil, field: "", problem: .form),
            ShapeReason(operation: 0, id: "a", file: nil, field: "", problem: .form),
            ShapeReason(operation: 1, id: nil, file: nil, field: "", problem: .form)
        ])
    }
    
    @Test("no two of a refusal's reasons are equal")
    func dropsEqualReasons() {
        // Given
        let reason = ShapeReason(file: "akasha", field: "/version", problem: .form)
        
        // When
        let sut = ShapeRefusal(reasons: [reason, reason, reason])
        
        // Then
        #expect(sut.reasons == [reason])
    }
    
    // MARK: - Public
    // MARK: - Private
}
