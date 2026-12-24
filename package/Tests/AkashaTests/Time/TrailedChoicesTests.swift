//
//  TrailedChoicesTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How a search's open choices are changed in place, checked in order, picked by their fewest children, and
/// restored exactly once undone to a mark.
@Suite("Trailed Choices Tests")
struct TrailedChoicesTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("the first check is due for every choice, in order, and numbers each in place")
    func checksEveryNewChoice() {
        // Given
        var sut = TrailedChoices(new: [Self.choice(1, 2), Self.choice(3, 4, 5), Self.choice(6, 7)])
        
        // When
        let due = sut.startCheck(changed: [], checked: 4)
        for (number, slot) in due.enumerated() {
            sut.keep(sut.choice(at: slot), number: number, at: slot)
        }
        
        // Then
        #expect(due.count == 3)
        #expect(sut.checked == 4)
        #expect(Self.described(sut) == ["0 [1, 2]", "1 [3, 4, 5]", "2 [6, 7]"])
    }
    
    @Test("a check is due for the new choices and those the agenda found changed, in order")
    func checksChangedAndNew() {
        // Given
        var sut = Self.numbered([Self.choice(1, 2), Self.choice(3, 4, 5), Self.choice(6, 7)])
        sut.add([Self.choice(8, 9)], from: 0)
        
        // When
        let due = sut.startCheck(changed: [2, 0], checked: 9)
        
        // Then
        #expect(due.map { sut.number(at: $0) } == [nil, 0, 2])
        #expect(due.map { Self.described(sut.choice(at: $0)) } == ["[8, 9]", "[1, 2]", "[6, 7]"])
        #expect(sut.checked == 9)
    }
    
    @Test("the choice picked is the first of the fewest children, definitions left out where they may not be")
    func picksFewestChildren() {
        // Given
        let sut = Self.numbered([
            Self.choice(1, 2, 3),
            Self.choice(4, 5, isDefinition: true),
            Self.choice(6, 7),
            Self.choice(8, 9)
        ])
        
        // When
        let ordinary = sut.next(allowsDefinitions: false)
        let any = sut.next(allowsDefinitions: true)
        
        // Then
        #expect(ordinary.map { Self.described(sut.choice(at: $0)) } == "[6, 7]")
        #expect(any.map { Self.described(sut.choice(at: $0)) } == "[4, 5]")
    }
    
    @Test("a choice that conflicts weighed is picked by its weight for each child, and so is one it opened")
    func picksHeaviest() {
        // Given
        var sut = Self.numbered([Self.choice(1, 2), Self.choice(3, 4, 5), Self.choice(6, 7)], isWeighing: true)
        let origin = sut.origin(at: 1)
        
        // When
        sut.weigh(origin)
        let heaviest = sut.next(allowsDefinitions: true)
        sut.remove(at: 1)
        let next = sut.next(allowsDefinitions: true)
        sut.add([Self.choice(8, 9, 10)], from: origin)
        let opened = sut.next(allowsDefinitions: true)
        
        // Then
        #expect(heaviest.map { Self.described(sut.choice(at: $0)) } == "[3, 4, 5]")
        #expect(next.map { Self.described(sut.choice(at: $0)) } == "[1, 2]")
        #expect(opened.map { Self.described(sut.choice(at: $0)) } == "[8, 9, 10]")
    }
    
    @Test("a choice is derived from the branches that added it and those that ruled out its other children")
    func derivesFromBranches() {
        // Given
        var sut = Self.numbered([Self.choice(1, 2)])
        sut.add([Self.choice(3, 4, 5)], from: 0, derivedFrom: DecisionLevels(2))
        let mark = sut.mark
        
        // When
        let slot = sut.startCheck(changed: [], checked: 3)[0]
        let kept = sut.choice(at: slot).filter { Self.node(reachedBy: $0) != 4 }
        sut.keep(kept, number: 1, at: slot, derivedFrom: DecisionLevels(5))
        let ruled = sut.levels(at: slot)
        
        // Then
        #expect(ruled == DecisionLevels(2).union(DecisionLevels(5)))
        #expect(sut.levels(at: 0) == .none)
        sut.undo(to: mark)
        #expect(sut.levels(at: slot) == DecisionLevels(2))
    }
    
    @Test("undoing to a mark restores the choices exactly: order, numbers, children, and where they were checked")
    func undoesToMark() {
        // Given
        var sut = Self.numbered([Self.choice(1, 2), Self.choice(3, 4, 5), Self.choice(6, 7, isDefinition: true)])
        let before = Self.described(sut)
        let mark = sut.mark
        
        // When
        let slots = sut.startCheck(changed: nil, checked: 12)
        sut.remove(at: slots[0])
        sut.keep(sut.choice(at: slots[1]).filter { Self.node(reachedBy: $0) != 4 }, number: 1, at: slots[1])
        sut.add([Self.choice(8, 9), Self.choice(10, 11)], from: 0)
        let added = sut.startCheck(changed: [], checked: 15)
        sut.keep(sut.choice(at: added[0]), number: 3, at: added[0])
        sut.keep(sut.choice(at: added[1]), number: 4, at: added[1])
        sut.branch(at: nil)
        let changed = Self.described(sut)
        sut.undo(to: mark)
        
        // Then
        #expect(changed == ["new [8, 9]", "new [10, 11]", "new [3, 5]", "new [6, 7]"])
        #expect(before == ["0 [1, 2]", "1 [3, 4, 5]", "2 [6, 7] defined"])
        #expect(Self.described(sut) == before)
        #expect(sut.checked == mark.checked)
        #expect(sut.startCheck(changed: [], checked: 20).isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// A choice of a difference from node 0 to each node, at most the node itself; with `isDefinition`, a definition.
    private static func choice(_ nodes: Int..., isDefinition: Bool = false) -> SearchChoice {
        SearchChoice(
            nodes.map { .atom(.difference(from: 0, to: $0, most: Bound(BigInteger($0)))) },
            isDefinition: isDefinition
        )
    }
    
    /// The choices, each checked once and numbered in order from 0, where the network had recorded no change.
    private static func numbered(_ choices: [SearchChoice], isWeighing: Bool = false) -> TrailedChoices {
        var choices = TrailedChoices(new: choices, isWeighing: isWeighing)
        for (number, slot) in choices.startCheck(changed: nil, checked: 0).enumerated() {
            choices.keep(choices.choice(at: slot), number: number, at: slot)
        }
        
        return choices
    }
    
    /// Each choice held, in order: its number, or `new`, the nodes its children reach, and whether it is a definition.
    private static func described(_ choices: TrailedChoices) -> [String] {
        choices.entries.map { entry in
            let number = entry.number.map(String.init) ?? "new"
            
            return "\(number) \(described(entry.choice))\(entry.choice.isDefinition ? " defined" : "")"
        }
    }
    
    /// The nodes the choice's children reach.
    private static func described(_ choice: SearchChoice) -> String {
        "\(choice.disjuncts.compactMap(node(reachedBy:)))"
    }
    
    /// The node a difference from node 0 reaches; `nil` for another formula.
    private static func node(reachedBy formula: TimeFormula) -> Int? {
        guard case let .atom(.difference(_, to, _)) = formula else { return nil }
        
        return to
    }
}
