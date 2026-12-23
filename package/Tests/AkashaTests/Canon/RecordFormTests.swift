//
//  RecordFormTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Record Form Tests")
struct RecordFormTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("each field a type computes nothing from is one of the fields help gives it")
    func namesUnreadFieldsOfItsOwn() {
        // Given
        let sut: [(fields: [String], unread: Set<String>)] = [
            (Entity.fields, Entity.unreadFields),
            (Event.fields, Event.unreadFields),
            (Rule.fields, Rule.unreadFields),
            (Branch.fields, Branch.unreadFields),
            (WorldCalendar.fields, WorldCalendar.unreadFields),
            (Recurrence.fields, Recurrence.unreadFields)
        ]
        
        // When
        let strays = sut.flatMap { type in
            type.unread.filter { name in !type.fields.contains { $0.hasPrefix("\"\(name)\"") } }
        }
        
        // Then
        #expect(strays.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
}
