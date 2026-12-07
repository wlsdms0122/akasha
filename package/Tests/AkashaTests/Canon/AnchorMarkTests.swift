//
//  AnchorMarkTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The anchor `{"mark": <name>}`, which names the start of a mark's event where the reader holds that mark.
@Suite("Anchor Mark Tests")
struct AnchorMarkTests {
    // MARK: - Property
    /// The marks of a view, the id of each mark's event by its name.
    private static let marks = ["scene": "mark-0"]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a mark the reader holds names the start of its event, and no id to look up")
    func readsMark() throws {
        // Given
        let reader = FormReader(marks: Self.marks)
        
        // When
        let sut = Anchor(try field(#"{"mark": "scene"}"#), bareIdPoint: .end, reader: reader)
        
        // Then
        #expect(sut == Anchor(event: "mark-0", point: .start))
        #expect(reader.problems.isEmpty)
        #expect(reader.references.isEmpty)
    }
    
    @Test("a mark is not of the anchor's form to a reader without marks, as a record's reader is")
    func refusesWithoutMarks() throws {
        // Given
        let reader = FormReader()
        
        // When
        let sut = Anchor(try field(#"{"mark": "scene"}"#), bareIdPoint: .start, reader: reader)
        
        // Then
        #expect(sut == nil)
        #expect(reader.problems == [FieldProblem(pointer: JSONPointer().appending("at"), problem: .form)])
    }
    
    @Test("a mark the reader does not hold, or one beside another member, is not of the anchor's form", arguments: [
        #"{"mark": "feast"}"#,
        #"{"mark": "scene", "point": "end"}"#
    ])
    func refusesOtherMark(text: String) throws {
        // Given
        let reader = FormReader(marks: Self.marks)
        
        // When
        let sut = Anchor(try field(text), bareIdPoint: .start, reader: reader)
        
        // Then
        #expect(sut == nil)
        #expect(reader.problems == [FieldProblem(pointer: JSONPointer().appending("at"), problem: .form)])
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The anchor `text` as the member `at` of an input.
    private func field(_ text: String) throws -> Field {
        Field(value: .object(try fixture.object(text)), pointer: JSONPointer().appending("at"))
    }
}
