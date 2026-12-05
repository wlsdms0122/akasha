//
//  RecordValidatorMock.swift
//  AkashaTests
//

@testable import Akasha

/// A validator whose stages are closures, each passing unless given one, that keeps the names of the stages it ran.
/// The world before a batch passes the stages, and the impact is the records part alone.
final class RecordValidatorMock: RecordValidator {
    // MARK: - Property
    private(set) var stages: [String] = []
    
    private let shapeStage: (WorldCopy) throws(StageRefusal<ShapeReason>) -> Void
    private let referenceStage: ([Record]) throws(StageRefusal<ReferenceReason>) -> Void
    private let timeStage: ([Record]) throws(StageRefusal<TimeReason>) -> Void
    private let checkStage: ([Record]) throws(StageRefusal<CheckReason>) -> Void
    
    // MARK: - Initializer
    init(
        shape: @escaping (WorldCopy) throws(StageRefusal<ShapeReason>) -> Void = { _ in },
        reference: @escaping ([Record]) throws(StageRefusal<ReferenceReason>) -> Void = { _ in },
        time: @escaping ([Record]) throws(StageRefusal<TimeReason>) -> Void = { _ in },
        check: @escaping ([Record]) throws(StageRefusal<CheckReason>) -> Void = { _ in }
    ) {
        self.shapeStage = shape
        self.referenceStage = reference
        self.timeStage = time
        self.checkStage = check
    }
    
    // MARK: - Lifecycle
    func shape(_ copy: WorldCopy) throws(StageRefusal<ShapeReason>) -> [Record] {
        stages.append("shape")
        try shapeStage(copy)
        
        return copy.records
    }
    
    func reference(_ canon: [Record]) throws(StageRefusal<ReferenceReason>) {
        stages.append("reference")
        try referenceStage(canon)
    }
    
    func time(_ canon: [Record]) throws(StageRefusal<TimeReason>) -> [Record] {
        stages.append("time")
        try timeStage(canon)
        
        return canon
    }
    
    func check(_ history: [Record]) throws(StageRefusal<CheckReason>) {
        stages.append("checks")
        try checkStage(history)
    }
    
    func history(of world: WorldCopy) -> [Record]? {
        world.records
    }
    
    func impact(of changes: [RecordChange], puts: Set<String>, before: [Record]?, after: [Record]) -> Impact {
        Impact(records: changes)
    }
    
    // MARK: - Public
    // MARK: - Private
}
