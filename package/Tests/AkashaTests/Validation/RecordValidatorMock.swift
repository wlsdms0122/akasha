//
//  RecordValidatorMock.swift
//  AkashaTests
//

@testable import Akasha

/// A validator whose phases are closures, each passing unless given one, that keeps the names of the phases it ran.
/// The world before a batch passes the phases, and the impact is the records part alone.
final class RecordValidatorMock: RecordValidator {
    // MARK: - Property
    private(set) var phases: [String] = []
    
    private let shapePhase: (WorldCopy) throws(PhaseRefusal<ShapeReason>) -> Void
    private let referencePhase: ([Record]) throws(PhaseRefusal<ReferenceReason>) -> Void
    private let timePhase: ([Record]) throws(PhaseRefusal<TimeReason>) -> Void
    private let checkPhase: ([Record]) throws(PhaseRefusal<CheckReason>) -> Void
    
    // MARK: - Initializer
    init(
        shape: @escaping (WorldCopy) throws(PhaseRefusal<ShapeReason>) -> Void = { _ in },
        reference: @escaping ([Record]) throws(PhaseRefusal<ReferenceReason>) -> Void = { _ in },
        time: @escaping ([Record]) throws(PhaseRefusal<TimeReason>) -> Void = { _ in },
        check: @escaping ([Record]) throws(PhaseRefusal<CheckReason>) -> Void = { _ in }
    ) {
        self.shapePhase = shape
        self.referencePhase = reference
        self.timePhase = time
        self.checkPhase = check
    }
    
    // MARK: - Lifecycle
    func shape(_ copy: WorldCopy) throws(PhaseRefusal<ShapeReason>) -> [Record] {
        phases.append("shape")
        try shapePhase(copy)
        
        return copy.records
    }
    
    func reference(_ canon: [Record]) throws(PhaseRefusal<ReferenceReason>) {
        phases.append("reference")
        try referencePhase(canon)
    }
    
    func time(_ canon: [Record]) throws(PhaseRefusal<TimeReason>) -> [Record] {
        phases.append("time")
        try timePhase(canon)
        
        return canon
    }
    
    func stored(_ canon: [Record]) -> [Record] {
        canon
    }
    
    func check(_ history: [Record]) throws(PhaseRefusal<CheckReason>) {
        phases.append("checks")
        try checkPhase(history)
    }
    
    func history(of world: WorldCopy) -> [Record]? {
        world.records
    }
    
    func impact(
        of changes: [RecordChange],
        puts: Set<String>,
        before: @escaping () -> [Record]?,
        after: [Record]
    ) -> Impact {
        Impact(records: changes)
    }
    
    // MARK: - Public
    // MARK: - Private
}
