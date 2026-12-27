//
//  SettledExistenceTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What a reading takes as settled of the places' existence.
@Suite("Settled Existence Tests")
struct SettledExistenceTests {
    // MARK: - Property
    private static let held = TimeConstraint([.difference(from: 2, to: 1, most: Bound(0))])
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("nothing is settled where no search is given")
    func settlesNothingWithoutSearch() {
        // Given
        let sut = SettledExistence()
        
        // When
        let isSure = sut.isSure("town", from: 2, to: 2, in: nil, where: Self.held)
        
        // Then
        #expect(!isSure)
    }
    
    @Test("a place surely exists where no history has it otherwise, once searched for each instant")
    func settlesWhereNoHistoryIsLeft() {
        // Given
        let sut = SettledExistence()
        var asked: [[TimeConstraint]] = []
        func mayMeet(_ constraints: [TimeConstraint]) -> Bool {
            asked.append(constraints)
            
            return false
        }
        
        // When
        let found = sut.settled(by: mayMeet) {
            [1, 2].map { _ in sut.isSure("town", from: 2, to: 2, in: nil, where: Self.held) }
        }
        
        // Then
        #expect(found == [true, true])
        #expect(asked == [[Self.held.negation()]])
    }
    
    @Test("what places an instant a reading makes is searched with it")
    func searchesWithWhatPlacesInstant() {
        // Given
        let sut = SettledExistence()
        let placed: [TimeAtom] = [.difference(from: 0, to: 2, most: Bound(5))]
        var asked: [[TimeConstraint]] = []
        func mayMeet(_ constraints: [TimeConstraint]) -> Bool {
            asked.append(constraints)
            
            return true
        }
        
        // When
        sut.place(2, by: placed)
        let isSure = sut.settled(by: mayMeet) {
            sut.isSure("town", from: 2, to: 2, in: nil, where: Self.held)
        }
        
        // Then
        #expect(!isSure)
        #expect(asked == [[Self.held.negation(), TimeConstraint(placed)]])
    }
    
    @Test("what a scope took as settled is a fact of it and of those inside it, though an earlier one found it")
    func givesFactsOfScope() {
        // Given
        let sut = SettledExistence()
        let placed = TimeConstraint([.difference(from: 0, to: 3, most: Bound(5))])
        let isSure = { (node: Int) in sut.isSure("town", from: node, to: node, in: nil, where: Self.held) }
        sut.place(3, by: [.difference(from: 0, to: 3, most: Bound(5))])
        
        // When
        let facts = (0..<2).map { _ in
            sut.settled(by: { _ in false }) {
                _ = [2, 2].map(isSure)
                
                return sut.settled(by: { _ in false }) {
                    _ = isSure(3)
                    
                    return sut.facts
                }
            }
        }
        let unsure = sut.settled(by: { _ in true }) {
            _ = isSure(4)
            
            return sut.facts
        }
        
        // Then
        #expect(facts == Array(repeating: [Self.held, Self.held.or(placed.negation())], count: 2))
        #expect(unsure.isEmpty)
        #expect(sut.facts.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
}
