//
//  AgeReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Which entries an impact's `age` lists, and in which order.
@Suite("Age Reader Tests")
struct AgeReaderTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an event has no ages on a side whose world does not hold it in the branch")
    func agesOfEventNotHeldInBranchAreNull() throws {
        // Given
        let both = try world(branches: ["br_a", "br_b"])
        let one = try world(branches: ["br_a"])
        let taken = try world(branches: ["br_a", "br_b"], holding: #", "branches": ["br_a"]"#)
        let sut = [
            AgeReader(before: both, after: one),
            AgeReader(before: both, after: taken),
            AgeReader(before: one, after: both)
        ]
        
        // When
        let changes = sut.map { $0.changes(in: ["br_a", "br_b"]).map(text) }
        
        // Then
        let four = #"{"least":4,"most":4}"#
        #expect(changes[0] == [entry(old: four, new: "null", branch: "br_b")])
        #expect(changes[1] == [entry(old: four, new: "null", branch: "br_b")])
        #expect(changes[2] == [entry(old: "null", new: four, branch: "br_b")])
    }
    
    @Test("an entry the event before lacks is compared with the ages of its entity at the event's start in the branch")
    func agesOfAddedEntryAreReadAtStartInBranch() throws {
        // Given
        let twice = [
            TimeFixture.event("ev_s", #"\#(TimeFixture.year(4)), \#(existing(#""ends": true"#))"#),
            TimeFixture.event("ev_r", #"\#(TimeFixture.year(2)), \#(existing(#""from": "ev_s""#))"#)
        ]
        let before = try world(branches: ["br_a", "br_b"], entries: "", others: twice)
        let after = try world(branches: ["br_a", "br_b"], holding: #", "branches": ["br_a"]"#, others: twice)
        let sut = AgeReader(before: before, after: after)
        
        // When
        let changes = sut.changes(in: ["br_a", "br_b"]).map(text)
        
        // Then
        #expect(changes == [entry(old: #"{"least":6,"most":6}"#, new: "null", branch: "br_b")])
    }
    
    @Test("entries of one entity in one event are ordered by their text, equal ones once")
    func entriesOfOneEventAreOrderedByText() throws {
        // Given
        let late = #"{"entity": "mara", "from": {"at": {"year": 7, "month": 2, "day": 1}}}"#
        let entries = #"\#(late), {"entity": "mara"}, {"entity": "mara"}"#
        let before = try world(branches: ["br_a"])
        let after = try world(branches: ["br_a", "br_b"], entries: entries)
        let sut = AgeReader(before: before, after: after)
        
        // When
        let changes = sut.changes(in: ["br_b"]).map(text)
        
        // Then
        #expect(changes == [
            entry(old: "null", new: #"{"least":4,"most":4}"#, branch: "br_b"),
            entry(old: "null", new: #"{"least":6,"most":6}"#, branch: "br_b")
        ])
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Mara, born as year 1 begins, in an event from month 2 of year 5 to year 9 with `entries`; `holding` is its
    /// `branches`, and `others` are records beside these.
    private func world(
        branches: [String],
        holding: String = "",
        entries: String = #"{"entity": "mara"}"#,
        others: [String] = []
    ) throws -> WorldHistory {
        let time = #""time": {"at": {"year": 5, "month": 2}}, "end": {"at": {"year": 9, "month": 2}}"#
        let records = branches.map { #"{"type": "branch", "id": "\#($0)"}"# } + [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            TimeFixture.event("ev_b", #"\#(TimeFixture.year(1)), "effects": [{"kind": "exists", "entity": "mara"}]"#),
            TimeFixture.event("ev_x", #"\#(time), "participants": [\#(entries)]\#(holding)"#)
        ] + others
        
        return try CanonValidator().time(try fixture.canon(records))
    }
    
    /// The `branches` and `effects` of an event of `br_b` that stops or starts Mara, as `field` says.
    private func existing(_ field: String) -> String {
        #""branches": ["br_b"], "effects": [{"kind": "exists", "entity": "mara", \#(field)}]"#
    }
    
    private func text(_ change: AgeChange) -> String {
        JSONWriter(form: .compact).write(change.json)
    }
    
    private func entry(old: String, new: String, branch: String) -> String {
        #"{"branch":"\#(branch)","entity":"mara","event":"ev_x","new":\#(new),"old":\#(old),"stage":null}"#
    }
}
