//
//  DeferredReadingsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The readings of positions in loose places, put off until one asks what such a place contains.
@Suite("Deferred Readings Tests")
struct DeferredReadingsTests {
    // MARK: - Property
    /// A yard and a hut that outlive their town, with a shed in the yard.
    private static let town = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "town", "kind": "place"}"#,
        #"{"type": "entity", "id": "yard", "kind": "place", "within": "town"}"#,
        #"{"type": "entity", "id": "shed", "kind": "place", "within": "yard"}"#,
        #"{"type": "entity", "id": "hut", "kind": "place", "within": "town"}"#,
        TimeFixture.event(
            "ev_fall",
            #"\#(TimeFixture.day(5)), "effects": [{"kind": "exists", "entity": "town", "ends": true}]"#
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a reading is false until a reading asks for a place in the loose one", arguments: [nil, "town", "shed"])
    func readsWhatIsAskedFor(asked: String?) throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let truth = self.truth(sut, table, named: "yard") { _ in
            Self.isAtStart(instant)
        }
        
        // When
        if let asked {
            sut.ask(asked)
        }
        
        // Then
        let isRead = asked == "shed"
        #expect(outcome(table, held(sut) + [truth]) == (isRead ? .found : .empty))
        #expect(outcome(table, held(sut) + [truth, Self.isLater(instant)]) == .empty)
        #expect(outcome(table, held(sut) + [Self.isLater(instant)]) == .found)
    }
    
    @Test("beside one that no position lies in a place, a reading holds where a trip keeps the loose place out then")
    func readsWhatIsKeptOut() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let (instant, other) = (table.makeNode(), table.makeNode())
        let truth = self.truth(sut, table, named: "yard", at: instant) { _ in .always }
        var read: [Int] = []
        var count = 0
        
        // When
        for node in [other, other, instant] {
            sut.ask(out: "town", of: "bob", at: node, in: nil) {
                count += 1
                
                return Self.keeping { _, node, _ in
                    read.append(node)
                    
                    return Self.isLater(node)
                }
            }
        }
        let constraints = held(sut) + [truth]
        
        // Then
        #expect(count == 2)
        #expect(read == [instant])
        #expect(outcome(table, constraints) == .found)
        #expect(outcome(table, constraints + [Self.isAtStart(other)]) == .found)
        #expect(outcome(table, constraints + [Self.isAtStart(instant)]) == .empty)
    }
    
    @Test("what is asked of one that is not in a place keeps the loose place out for a reading of that one alone")
    func readsWhatIsKeptOutOfSame() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let truth = self.truth(sut, table, named: "yard", by: "carol", at: instant) { _ in .always }
        
        // When
        sut.ask(out: "town", of: "bob", at: instant, in: nil) { Self.keeping { _, _, _ in .always } }
        let ofOther = outcome(table, held(sut) + [truth])
        let shared = self.truth(sut, table, named: "yard", by: "bob", at: instant) { _ in .always }
        let ofBoth = outcome(table, held(sut) + [truth])
        
        // Then
        #expect(ofOther == .empty)
        #expect(shared == truth)
        #expect(ofBoth == .found)
    }
    
    @Test("a reading a record asks for as kept out alone is closed for the record and open for a question")
    func settlesWhatIsKeptOut() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let truth = sut.reading(record: "st_shed") {
            sut.ask(out: "town", of: "bob", at: instant, in: nil) { Self.keeping { _, _, _ in .never } }
            
            return self.truth(sut, table, named: "yard", at: instant) { _ in .always }
        }
        
        // When
        let settled = (sut.settle()["st_shed"] ?? []).map(\.constraint)
        let closing = (sut.closing(isWhole: false)["st_shed"] ?? []).map(\.constraint)
        let asked = sut.scoped(isExhaustive: false) {
            sut.ask(out: "road", of: "bob", at: instant, in: nil) { Self.keeping { _, _, _ in .always } }
            
            return outcome(table, held(sut) + [truth])
        }
        
        // Then
        #expect(settled.isEmpty)
        #expect(outcome(table, closing + [truth]) == .empty)
        #expect(asked == .found)
        #expect(outcome(table, held(sut) + [truth]) == .empty)
    }
    
    @Test("what a scope asks for is forgotten after it, and what the records put off stays open for the next")
    func forgetsWhatScopeAsks() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let truth = sut.reading(record: "st_shed") {
            truth(sut, table, named: "yard") { _ in
                Self.isAtStart(instant)
            }
        }
        
        // When
        let settled = (sut.settle()["st_shed"] ?? []).map(\.constraint)
        let closing = (sut.closing(isWhole: false)["st_shed"] ?? []).map(\.constraint)
        let asked = sut.scoped(isExhaustive: false) {
            sut.ask("yard")
            
            return outcome(table, held(sut) + [truth])
        }
        let whole = sut.scoped(isExhaustive: true) { outcome(table, held(sut) + [truth]) }
        
        // Then
        #expect(settled.isEmpty)
        #expect(outcome(table, closing + [truth]) == .empty)
        #expect(asked == .found)
        #expect(whole == .found)
        #expect(outcome(table, held(sut) + [truth]) == .empty)
    }
    
    @Test("a reading a record asks for is the record's, with those it asks for in turn")
    func settlesWhatRecordsAsk() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let truth = sut.reading(record: "st_shed") {
            sut.ask("shed")
            
            return truth(sut, table, named: "outer") { _ in
                truth(sut, table, named: "inner") { _ in
                    Self.isAtStart(instant)
                }
            }
        }
        
        // When
        let settled = (sut.settle()["st_shed"] ?? []).map(\.constraint)
        let closing = (sut.closing(isWhole: false)["st_shed"] ?? []).map(\.constraint)
        
        // Then
        #expect(closing.isEmpty)
        #expect(outcome(table, settled + [truth]) == .found)
        #expect(outcome(table, settled + [truth, Self.isLater(instant)]) == .empty)
        #expect(sut.constraints.isEmpty)
    }
    
    @Test("a reading left put off is the same one after those before it are settled")
    func keepsReadingsLeft() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let read = { (loose: String) in
            sut.truth(
                in: loose,
                named: [loose],
                by: "bob",
                at: 0,
                isNegated: false,
                isGrounded: true,
                branch: nil,
                into: TruthDefinitions(table: table)
            ) { _ in .always }
        }
        let truth = sut.reading(record: "st_shed") {
            sut.ask("yard")
            _ = read("yard")
            
            return read("hut")
        }
        
        // When
        _ = sut.settle()
        
        // Then
        #expect(sut.reading(record: "st_shed") { read("hut") } == truth)
    }
    
    @Test("a search reads what is asked for only while neither bound decides it", arguments: [
        (false, true, 0, SearchOutcome.found),
        (true, false, 0, .empty),
        (true, true, 2, .found)
    ])
    func readsLayersSearchNeeds(isNeeded: Bool, isMet: Bool, layers: Int, expected: SearchOutcome) throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        var read: [String] = []
        let truth = self.truth(sut, table, named: "outer") { _ in
            read.append("outer")
            
            return truth(sut, table, named: "inner") { _ in
                read.append("inner")
                
                return Self.isAtStart(instant)
            }
        }
        let added = (isNeeded ? [truth] : []) + (isMet ? [] : [Self.isAtStart(instant), Self.isLater(instant)])
        
        // When
        sut.ask("yard")
        let search = { (held: [String?: [TimeConstraint]]) in outcome(table, held.flatMap(\.value) + added) }
        let outcome = sut.outcome(of: search, witnessedBy: search)
        
        // Then
        #expect(outcome == expected)
        #expect(read == Array(["outer", "inner"].prefix(layers)))
    }
    
    @Test("where every reading counts as asked, one is defined with the reading that comes to it")
    func definesWithReadingWhereExhaustive() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let definitions = TruthDefinitions(table: table)
        
        // When
        let (truth, constraints) = sut.scoped(isExhaustive: true) {
            sut.hold(in: "yard", named: ["held"], by: "bob", at: instant, branch: nil, into: definitions) {
                [Self.isAtStart(instant)]
            }
            let truth = sut.truth(
                in: "yard",
                named: ["yard"],
                by: "bob",
                at: instant,
                isNegated: false,
                isGrounded: true,
                branch: nil,
                into: definitions
            ) { _ in
                Self.isLater(instant)
            }
            
            return (truth, held(sut))
        }
        
        // Then
        #expect(constraints.isEmpty)
        #expect(outcome(table, definitions.constraints) == .found)
        #expect(outcome(table, definitions.constraints + [truth]) == .empty)
    }
    
    @Test("readings of one record share what they define")
    func sharesDefinitions() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        var read = 0
        let truths = ["one", "other"].map { name in
            truth(sut, table, named: name) { definitions in
                definitions.truth(named: ["shared"]) {
                    read += 1
                    
                    return Self.isAtStart(instant)
                }
            }
        }
        
        // When
        sut.ask("yard")
        let constraints = held(sut)
        
        // Then
        #expect(read == 1)
        #expect(truths.allSatisfy { outcome(table, constraints + [$0, Self.isLater(instant)]) == .empty })
    }
    
    @Test("readings of one record in two branches define each its own")
    func definesInEachBranch() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let readings = [("here", Self.isAtStart(instant)), ("there", Self.isLater(instant))]
        let truths = sut.reading(record: "st_shed") {
            readings.map { branch, constraint in
                truth(sut, table, named: "yard", branch: branch) { definitions in
                    definitions.truth(named: ["shared"]) { constraint }
                }
            }
        }
        
        // When
        sut.ask("yard")
        let constraints = held(sut)
        
        // Then
        #expect(truths.allSatisfy { outcome(table, constraints + [$0]) == .found })
        #expect(outcome(table, constraints + truths) == .empty)
    }
    
    @Test("what keeps a loose place out in no history of the records is not read", arguments: [false, true])
    func readsWhatMayKeepOut(isRuledOut: Bool) throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        var isRead = false
        let truth = sut.reading(record: "st_shed") {
            sut.ask(out: "town", of: "bob", at: instant, in: nil) { Self.keeping { _, _, _ in .always } }
            
            return self.truth(sut, table, named: "yard", at: instant) { _ in
                isRead = true
                
                return .always
            }
        }
        
        // When
        let closing = (sut.closing { _ in isRuledOut }["st_shed"] ?? []).map(\.constraint)
        let isReadForAll = isRead
        let closingOfAny = (sut.closing(isWhole: false)["st_shed"] ?? []).map(\.constraint)
        
        // Then
        #expect(isReadForAll == !isRuledOut)
        #expect(outcome(table, closing + [truth]) == (isRuledOut ? .empty : .found))
        #expect(outcome(table, closingOfAny + [truth]) == .found)
    }
    
    @Test("what the records rule out is searched for once, whatever scopes read it")
    func searchesOnce() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let (instant, other) = (table.makeNode(), table.makeNode())
        let truth = sut.reading(record: "st_shed") {
            self.truth(sut, table, named: "yard", at: instant) { _ in .always }
        }
        var count = 0
        _ = sut.closing { _ in
            count += 1
            
            return false
        }
        
        // When
        let outcomes = (0..<2).map { _ in
            sut.scoped(isExhaustive: false, isWhole: true) {
                sut.ask(out: "town", of: "bob", at: other, in: nil) { Self.keeping { _, _, _ in .always } }
                
                return outcome(table, held(sut) + [truth])
            }
        }
        
        // Then
        #expect(outcomes == [.found, .found])
        #expect(count == 2)
    }
    
    @Test("a reading and its opposite are not both true, known before either is read", arguments: [nil, "here"])
    func excludesOpposite(branch: String?) throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let read = { (_: TruthDefinitions) in TimeConstraint.always }
        let (holding, failing) = (
            sut.reading(record: "st_shed") { truth(sut, table, named: "yard", of: read) },
            sut.reading(record: "st_yard") {
                truth(sut, table, named: "yard", isNegated: true, branch: branch, of: read)
            }
        )
        
        // When
        sut.ask("yard")
        let constraints = held(sut)
        
        // Then
        #expect(outcome(table, constraints + [holding, failing]) == (branch == nil ? .empty : .found))
        #expect([holding, failing].allSatisfy { outcome(table, constraints + [$0]) == .found })
    }
    
    @Test("where a place is asked for as kept out alone, what holds no node is read once a node of it is")
    func readsBindingWithNodes() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let truth = self.truth(sut, table, named: "yard") { _ in
            sut.hold(
                in: "yard",
                named: ["held"],
                by: "bob",
                at: instant,
                branch: nil,
                into: TruthDefinitions(table: table)
            ) {
                [Self.isAtStart(instant)]
            }
            
            return Self.isLater(instant)
        }
        let search = { (held: [String?: [TimeConstraint]]) in outcome(table, held.flatMap(\.value) + [truth]) }
        
        // When
        sut.ask(out: "town", of: "bob", at: instant, in: nil) { Self.keeping { _, _, _ in .always } }
        let outcome = sut.outcome(of: search, witnessedBy: search)
        
        // Then
        #expect(outcome == .empty)
    }
    
    @Test("what binds one position in a loose place is read with a node there, whichever position that is read for")
    func readsBindingOfEach() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let truth = self.truth(sut, table, named: "yard", by: "bob", at: instant) { _ in .always }
        sut.hold(
            in: "yard",
            named: ["held"],
            by: "bob",
            at: instant,
            branch: nil,
            into: TruthDefinitions(table: table)
        ) {
            [Self.isAtStart(instant)]
        }
        _ = self.truth(sut, table, named: "other", by: "carol", at: instant) { _ in .always }
        
        // When
        sut.ask(out: "town", of: "carol", at: instant, in: nil) { Self.keeping { _, _, _ in .always } }
        let constraints = held(sut) + [truth]
        
        // Then
        #expect(outcome(table, constraints) == .found)
        #expect(outcome(table, constraints + [Self.isLater(instant)]) == .empty)
    }
    
    @Test("each scope that reads what a record put off holds all it defines")
    func definesInEachScope() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        let truth = sut.reading(record: "st_shed") {
            truth(sut, table, named: "yard") { definitions in
                definitions.truth(named: ["shared"]) { Self.isAtStart(instant) }
            }
        }
        _ = sut.settle()
        
        // When
        let outcomes = (0..<2).map { _ in
            sut.scoped(isExhaustive: false) {
                sut.ask("yard")
                
                return outcome(table, held(sut) + [truth, Self.isLater(instant)])
            }
        }
        
        // Then
        #expect(outcomes == [.empty, .empty])
    }
    
    @Test("what may keep a place out in no history of the records by its time alone is not read")
    func readsWhatMayKeepByTime() throws {
        // Given
        let table = PointTable()
        let sut = DeferredReadings(containment: PlaceContainment(canon: try fixture.canon(Self.town)), table: table)
        let instant = table.makeNode()
        var isRead = false
        let truth = sut.reading(record: "st_shed") {
            sut.ask(out: "town", of: "bob", at: instant, in: nil) {
                (loose: ["yard"], mayKeep: { _, node in Self.isLater(node) }, read: { _, _, _ in
                    isRead = true
                    
                    return .always
                })
            }
            
            return self.truth(sut, table, named: "yard", at: instant) { _ in .always }
        }
        
        // When
        let closing = (sut.closing { $0 == [Self.isLater(instant)] }["st_shed"] ?? []).map(\.constraint)
        
        // Then
        #expect(!isRead)
        #expect(outcome(table, closing + [truth]) == .empty)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// What keeps the yard out where `read` says, and may at every instant.
    private static func keeping(_ read: @escaping (String, Int, TruthDefinitions) -> TimeConstraint) -> (
        loose: Set<String>,
        mayKeep: (String, Int) -> TimeConstraint,
        read: (String, Int, TruthDefinitions) -> TimeConstraint
    ) {
        (loose: ["yard"], mayKeep: { _, _ in .always }, read: read)
    }
    
    private static func isAtStart(_ node: Int) -> TimeConstraint {
        TimeConstraint([.difference(from: 0, to: node, most: Bound(0)), .difference(from: node, to: 0, most: Bound(0))])
    }
    
    private static func isLater(_ node: Int) -> TimeConstraint {
        TimeConstraint([.difference(from: node, to: 0, most: Bound(-1))])
    }
    
    private func truth(
        _ sut: DeferredReadings,
        _ table: PointTable,
        named name: String,
        by entity: String = "bob",
        at instant: Int = 0,
        isNegated: Bool = false,
        branch: String? = nil,
        of read: @escaping (TruthDefinitions) -> TimeConstraint
    ) -> TimeConstraint {
        sut.truth(
            in: "yard",
            named: [name],
            by: entity,
            at: instant,
            isNegated: isNegated,
            isGrounded: !isNegated,
            branch: branch,
            into: TruthDefinitions(table: table),
            of: read
        )
    }
    
    private func held(_ sut: DeferredReadings) -> [TimeConstraint] {
        sut.constraints.flatMap(\.value)
    }
    
    private func outcome(_ table: PointTable, _ constraints: [TimeConstraint]) -> SearchOutcome {
        TimeNetwork(nodeCount: table.count, constraints: constraints).outcome
    }
}
