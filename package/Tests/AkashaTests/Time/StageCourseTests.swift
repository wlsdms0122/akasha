//
//  StageCourseTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The line of each reading where an entity's stages are one course, and none where a stage merges or a reading
/// reaches two roots.
@Suite("Stage Course Tests")
struct StageCourseTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("readings whose stops may belong to each other still reach their one root, all on one line")
    func givesRootThroughCycleOfCandidates() {
        // Given
        let born = StageKey(entity: "mara", start: "ev_born")
        let first = StageKey(entity: "mara", start: "ev_back1")
        let second = StageKey(entity: "mara", start: "ev_back2")
        let sut = StageCourse(
            stages: [born, first, second],
            branches: [nil],
            froms: [first: ["ev_gone1"], second: ["ev_gone2"]],
            candidates: ["ev_gone1": [born, second], "ev_gone2": [born, first]],
            holders: ["ev_born": [nil], "ev_back1": [nil], "ev_back2": [nil], "ev_gone1": [nil], "ev_gone2": [nil]]
        )
        
        // When
        let lines = sut.lines?[nil]
        
        // Then
        let line: [String?: Set<StageKey>] = [nil: [born, first, second]]
        #expect(lines == [born: line, first: line, second: line])
    }
    
    @Test("a reading whose stop may belong to stages of two roots gives no course")
    func givesNoCourseWhereReadingReachesTwoRoots() {
        // Given
        let born = StageKey(entity: "mara", start: "ev_born")
        let arrived = StageKey(entity: "mara", start: "ev_arrive")
        let back = StageKey(entity: "mara", start: "ev_back")
        let sut = StageCourse(
            stages: [born, arrived, back],
            branches: [nil],
            froms: [back: ["ev_gone"]],
            candidates: ["ev_gone": [born, arrived]],
            holders: ["ev_born": [nil], "ev_arrive": [nil], "ev_back": [nil], "ev_gone": [nil]]
        )
        
        // When
        let lines = sut.lines
        
        // Then
        #expect(lines == nil)
    }
    
    @Test("a stage started from two stops gives no course")
    func givesNoCourseWhereStageMerges() {
        // Given
        let born = StageKey(entity: "mara", start: "ev_born")
        let back = StageKey(entity: "mara", start: "ev_back")
        let sut = StageCourse(
            stages: [born, back],
            branches: [nil],
            froms: [back: ["ev_gone", "ev_lost"]],
            candidates: ["ev_gone": [born], "ev_lost": [born]],
            holders: ["ev_born": [nil], "ev_back": [nil], "ev_gone": [nil], "ev_lost": [nil]]
        )
        
        // When
        let lines = sut.lines
        
        // Then
        #expect(lines == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
}
