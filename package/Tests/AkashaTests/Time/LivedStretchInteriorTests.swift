//
//  LivedStretchInteriorTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The points read inside a lived stretch: one entered for every reader of the history, one looked up for one reading.
@Suite("Lived Stretch Interior Tests")
struct LivedStretchInteriorTests {
    // MARK: - Property
    private let parser = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a point read without being entered takes an origin of its own that no later reading reads")
    func readEntersNothing() throws {
        // Given
        let table = PointTable()
        let sut = LivedStretchInterior(table: table)
        let origins = try stretchOrigins(in: table)
        let point = table.makeNode()
        let entered = sut.origin(of: point, inside: origins)
        let unread = table.makeNode()
        
        // When
        let first = sut.read(unread, inside: origins)
        let second = sut.read(unread, inside: origins)
        
        // Then
        #expect(first.earlier == [.point(node: point, origin: entered.origin)])
        #expect(first.origin != second.origin)
        #expect(second.earlier == first.earlier)
    }
    
    @Test("a point entered before is read from its origin, after the entries read before it")
    func readFindsEntered() throws {
        // Given
        let table = PointTable()
        let sut = LivedStretchInterior(table: table)
        let origins = try stretchOrigins(in: table)
        let earlier = sut.origin(of: table.makeNode(), inside: origins)
        let node = table.makeNode()
        let entered = sut.origin(of: node, inside: origins)
        _ = sut.origin(of: table.makeNode(), inside: origins)
        
        // When
        let read = sut.read(node, inside: origins)
        
        // Then
        #expect(read.origin == entered.origin)
        #expect(read.earlier.count == 1)
        #expect(read.earlier.first?.lower.origin == earlier.origin)
    }
    
    @Test("the entries inside a stretch are each point and split read there, in the order first read")
    func listsEntries() throws {
        // Given
        let table = PointTable()
        let sut = LivedStretchInterior(table: table)
        let origins = try stretchOrigins(in: table)
        let point = table.makeNode()
        let entered = sut.origin(of: point, inside: origins)
        let split = sut.split(inside: origins, isGapped: false)
        _ = sut.read(table.makeNode(), inside: origins)
        
        // When
        let entries = sut.entries(inside: origins)
        
        // Then
        #expect(entries == [.point(node: point, origin: entered.origin), split.split])
    }
    
    // MARK: - Public
    // MARK: - Private
    /// A stretch of a year over nodes of `table`, with origins of their own before and after it.
    private func stretchOrigins(in table: PointTable) throws -> LivedStretchOrigins {
        let value = try parser.parse(#"{"year": 1}"#)
        let span = try #require(Span(Field(value: value, pointer: JSONPointer()), reader: FormReader()))
        let stretch = LivedStretch(
            event: "ev_cave",
            entry: 0,
            start: table.makeNode(),
            end: table.makeNode(),
            span: SpanRange(span),
            pick: StagePick(stages: [StageKey(entity: "mira", start: "ev_birth")], node: nil)
        )
        
        return LivedStretchOrigins(stretch: stretch, before: table.makeNode(), after: table.makeNode())
    }
}
