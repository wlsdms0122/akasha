//
//  StagePickTableTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The pick node of each reference, one for every reading of it, and of an entity at each instant.
@Suite("Stage Pick Table Tests")
struct StagePickTableTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a reference read twice reads one node, and another reference of the event another")
    func givesOneNodePerReference() {
        // Given
        let sut = StagePickTable(table: PointTable())
        let effect = JSONPointer().appending("effects").appending(0)
        let participant = JSONPointer().appending("participants").appending(0)
        
        // When
        let first = sut.node(at: "ev_cut", field: effect, in: nil)
        let again = sut.node(at: "ev_cut", field: effect, in: nil)
        let other = sut.node(at: "ev_cut", field: participant, in: nil)
        let elsewhere = sut.node(at: "ev_heal", field: effect, in: nil)
        
        // Then
        #expect(first == again)
        #expect(Set([first, other, elsewhere]).count == 3)
    }
    
    @Test("an entity read twice at one instant reads one node, and in another branch another")
    func givesOneNodePerInstant() {
        // Given
        let table = PointTable()
        let sut = StagePickTable(table: table)
        let noon = table.makeNode()
        
        // When
        let first = sut.node(of: "mira", at: noon, in: "a")
        let again = sut.node(of: "mira", at: noon, in: "a")
        let elsewhere = sut.node(of: "mira", at: noon, in: "b")
        let other = sut.node(of: "joss", at: noon, in: "a")
        
        // Then
        #expect(first.node == again.node)
        #expect(Set([first.node, elsewhere.node, other.node]).count == 3)
    }
    
    @Test("picks at two nodes of one instant name one stage, and at two instants any two")
    func agreesAtOneInstant() {
        // Given
        let table = PointTable()
        let sut = StagePickTable(table: table)
        let (noon, bell) = (table.makeNode(), table.makeNode())
        let first = StageKey(entity: "mira", start: "ev_birth")
        let later = StageKey(entity: "mira", start: "ev_arrive")
        func isFound(_ constraints: [TimeConstraint]) -> Bool {
            TimeNetwork(nodeCount: table.count, constraints: constraints).outcome == .found
        }
        
        // When
        let atNoon = sut.node(of: "mira", at: noon, in: nil)
        let atBell = sut.node(of: "mira", at: bell, in: nil)
        
        // Then
        let picked = [
            atNoon.agreement,
            atBell.agreement,
            TimeConstraint(StagePick(stages: [first, later], node: atNoon.node).picking(first)),
            TimeConstraint(StagePick(stages: [first, later], node: atBell.node).picking(later))
        ]
        let isTogether = TimeConstraint([
            .difference(from: noon, to: bell, most: Bound(0)),
            .difference(from: bell, to: noon, most: Bound(0))
        ])
        #expect(isFound(picked))
        #expect(!isFound(picked + [isTogether]))
    }
    
    @Test("a pick at an instant made in a scope is dropped after it, and one made before is kept")
    func dropsPicksOfScope() {
        // Given
        let table = PointTable()
        let sut = StagePickTable(table: table)
        let (noon, bell) = (table.makeNode(), table.makeNode())
        let kept = sut.node(of: "mira", at: noon, in: nil).node
        
        // When
        let scoped = sut.scoped { sut.node(of: "mira", at: noon, in: nil).node }
        sut.scoped { _ = sut.node(of: "joss", at: bell, in: nil) }
        
        // Then
        #expect(scoped == kept)
        #expect(sut.isRead("mira", in: nil))
        #expect(!sut.isRead("joss", in: nil))
    }
    
    @Test("a rule binds the picks read before and after it, where its truth node is true, and none in the next scope")
    func bindsPicksByRule() throws {
        // Given
        let table = PointTable()
        let sut = StagePickTable(table: table)
        let (noon, bell) = (table.makeNode(), table.makeNode())
        let known = sut.node(of: "mira", at: noon, in: nil).node
        let stages = ["ev_birth", "ev_arrive"].map { StageKey(entity: "mira", start: $0) }
        let truth = table.makeNode()
        // Fails where the pick is the first stage, in a window of every instant.
        let rule = WindowRule(
            truth: truth,
            entities: ["mira"],
            moment: .anchor(Anchor(event: "ev_noon", point: .start)),
            window: StageWindow(definitions: [], lowers: [], uppers: []),
            held: { _ in .none },
            reader: TimeFormReader(table: table, frames: [:], reference: nil)
        ) { node in
            let pick = sut.node(of: "mira", at: node, in: nil).node
            
            return DefinitionalForm(TimeConstraint(StagePick(stages: stages, node: pick).picking(stages[0])))
        }
        func isFound(_ node: Int, _ constraints: [TimeConstraint], isBinding: Bool) -> Bool {
            let picked = TimeConstraint(StagePick(stages: stages, node: node).picking(stages[1]))
            let bound = ChoiceTable.truth(of: truth, isNegated: !isBinding)
            
            return TimeNetwork(nodeCount: table.count, constraints: constraints + [picked, bound]).outcome == .found
        }
        
        // When
        let read = sut.scoped { (met: sut.binding(rule, in: nil).met, later: sut.node(of: "mira", at: bell, in: nil)) }
        let next = sut.node(of: "mira", at: bell, in: nil)
        
        // Then
        let met = read.met.flatMap(\.constraints)
        #expect(!isFound(known, met, isBinding: true))
        #expect(isFound(known, met, isBinding: false))
        #expect(!isFound(read.later.node, [read.later.agreement], isBinding: true))
        #expect(isFound(read.later.node, [read.later.agreement], isBinding: false))
        #expect(isFound(next.node, [next.agreement], isBinding: true))
    }
    
    // MARK: - Public
    // MARK: - Private
}
