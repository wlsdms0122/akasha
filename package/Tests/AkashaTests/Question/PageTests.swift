//
//  PageTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Page Tests")
struct PageTests {
    // MARK: - Property
    /// An answer whose list `ids` holds five entries, beside a member the page leaves as it is.
    private static let members = [
        JSONMember(name: "exact", value: .bool(false)),
        JSONMember(name: "ids", value: .array(["a", "b", "c", "d", "e"].map { JSONValue.string($0) }))
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a page before the end holds size entries after skip, and more counts those after it")
    func cutsWithMore() throws {
        // Given
        let sut = try page(#"{"size": 2, "skip": 1}"#)
        
        // When
        let members = sut?.cut(Self.members, list: "ids")
        
        // Then
        #expect(members == [
            JSONMember(name: "exact", value: .bool(false)),
            JSONMember(name: "ids", value: .array([.string("b"), .string("c")])),
            JSONMember(name: "more", value: JSONValue(2))
        ])
    }
    
    @Test("the last page holds no more, and a skip past the end gives an empty list")
    func cutsAtEnd() throws {
        // Given
        let sut = (last: try page(#"{"size": 4, "skip": 3}"#), past: try page(#"{"size": 1, "skip": 9}"#))
        
        // When
        let last = sut.last?.cut(Self.members, list: "ids")
        let past = sut.past?.cut(Self.members, list: "ids")
        
        // Then
        #expect(last == [Self.members[0], JSONMember(name: "ids", value: .array([.string("d"), .string("e")]))])
        #expect(past == [Self.members[0], JSONMember(name: "ids", value: .array([]))])
    }
    
    @Test("a size of 0, a negative skip and a member the page does not take are each not of its form")
    func refusesForm() throws {
        // Given
        let reader = FormReader()
        let field = Field(
            value: try JSONParser().parse(Array(#"{"size": 0, "skip": -1, "limit": 1}"#.utf8)),
            pointer: JSONPointer().appending("page")
        )
        
        // When
        let sut = Page(field, reader: reader)
        
        // Then
        #expect(sut == nil)
        #expect(reader.problems.map(\.pointer.text) == ["/page/size", "/page/limit", "/page/skip"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func page(_ text: String) throws -> Page? {
        let field = Field(value: try JSONParser().parse(Array(text.utf8)), pointer: JSONPointer().appending("page"))
        
        return Page(field, reader: FormReader())
    }
}
