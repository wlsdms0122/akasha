//
//  AnchorPointTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The point of an event a bare event id names, which the form holding the anchor decides (AKASHA-8, Points).
@Suite("Anchor Point Tests")
struct AnchorPointTests {
    // MARK: - Property
    /// Time forms, each with the point its anchor names.
    private static let timeForms: [(String, EventPoint)] = [
        (#"{"after": "ev_a"}"#, .end),
        (#"{"after": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 1}}}"#, .end),
        (#"{"after": "ev_a", "offset": {"day": 1}}"#, .end),
        (#"{"before": "ev_a"}"#, .start),
        (#"{"before": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 1}}}"#, .start),
        (#"{"before": "ev_a", "offset": {"day": 1}}"#, .start),
        (#"{"after": {"event": "ev_a", "point": "start"}}"#, .start),
        (#"{"before": {"event": "ev_a", "point": "end"}, "offset": {"day": 1}}"#, .end)
    ]
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a bare id names the end in an after form and the start in a before form", arguments: timeForms)
    func timeFormNamesPointByDirection(text: String, point: EventPoint) throws {
        // Given
        let field = Field(value: .object(try fixture.object(text)), pointer: JSONPointer())
        
        // When
        let sut = TimeForm(field, reader: FormReader(), isPartialDateAllowed: false)
        
        // Then
        #expect(anchor(of: sut) == Anchor(event: "ev_a", point: point))
    }
    
    @Test("a bare event id where an anchor places a point at the event names its start")
    func momentNamesStart() {
        // Given
        let field = Field(value: .string("ev_a"), pointer: JSONPointer())
        
        // When
        let sut = Moment(field, reader: FormReader())
        
        // Then
        #expect(sut == .anchor(Anchor(event: "ev_a", point: .start)))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func anchor(of form: TimeForm?) -> Anchor? {
        switch form {
        case let .offset(_, anchor, _, _, _), let .bound(_, anchor):
            return anchor
            
        default:
            return nil
        }
    }
}
