//
//  BatchApplier.swift
//  Akasha
//

// Applies a batch to a world (AKASHA-1; AKASHA-7, `apply`): applies it to a copy of the world's records, holds the
// copy to the stages in order, and either refuses at the first that finds anything, writing nothing, or writes the
// accepted batch and reports its impact.
struct BatchApplier<Validator: RecordValidator> {
    // MARK: - Property
    let bundle: WorldBundle
    let validator: Validator
    
    private let parser = JSONParser()
    
    // MARK: - Initializer
    init(bundle: WorldBundle, validator: Validator) {
        self.bundle = bundle
        self.validator = validator
    }
    
    // MARK: - Public
    // Takes the world's write lock before it reads the world and holds it until the batch is written; a refusal
    // drops the lock, and closing its connection rolls back what it holds, so nothing is written.
    func apply(_ text: [UInt8]) throws -> Impact {
        let value = try batch(text)
        let lock = try writeLock()
        let acceptance = try accept(value, world: lock.world)
        try lock.write(acceptance.batch)
        
        return acceptance.impact
    }
    
    // Applies and validates the batch as `apply` does and reports the same refusal or impact, but takes no write
    // lock and writes nothing.
    func dryRun(_ text: [UInt8]) throws -> Impact {
        let value = try batch(text)
        let world = try world()
        
        return try accept(value, world: world).impact
    }
    
    // MARK: - Private
    // A batch that is not JSON refuses with one reason at the whole batch (AKASHA-7, Commands).
    private func batch(_ text: [UInt8]) throws(Refusal) -> JSONValue {
        guard let value = try? parser.parse(text) else {
            throw .shape(StageRefusal(reasons: [ShapeReason(file: nil, field: "", problem: .form)]))
        }
        
        return value
    }
    
    private func writeLock() throws -> WriteLock {
        do {
            return try bundle.lock()
        } catch let refusal as StageRefusal<ShapeReason> {
            throw Refusal.shape(refusal)
        }
    }
    
    private func world() throws -> World {
        do {
            return try bundle.read()
        } catch let refusal as StageRefusal<ShapeReason> {
            throw Refusal.shape(refusal)
        }
    }
    
    private func accept(_ value: JSONValue, world: World) throws(Refusal) -> Acceptance {
        var reasons: [ShapeReason] = []
        let batch = BatchReader().read(value, reasons: &reasons)
        var copy = WorldCopy(records: world.records)
        reasons += batch.apply(to: &copy)
        reasons += copy.records.flatMap { recordReasons(of: $0, in: copy) }
        
        let canon: Validator.Canon
        do throws(StageRefusal<ShapeReason>) {
            canon = try validator.shape(copy)
        } catch {
            throw .shape(StageRefusal(reasons: written(reasons + error.reasons, in: copy)))
        }
        guard reasons.isEmpty else { throw .shape(StageRefusal(reasons: written(reasons, in: copy))) }
        
        do throws(StageRefusal<ReferenceReason>) {
            try validator.reference(canon)
        } catch {
            throw .reference(error)
        }
        
        let history: Validator.History
        do throws(StageRefusal<TimeReason>) {
            history = try validator.time(canon)
        } catch {
            throw .time(error)
        }
        
        let acceptance = Acceptance(batch: batch, copy: copy)
        do throws(StageRefusal<CheckReason>) {
            try validator.check(history)
        } catch {
            throw .checks(error, impact: acceptance.impact)
        }
        
        return acceptance
    }
    
    private func written(_ reasons: [ShapeReason], in copy: WorldCopy) -> [ShapeReason] {
        guard copy.hasBranches else { return reasons }
        
        return reasons.map { $0.inBranchedWorld() }
    }
    
    // A record is an object with a string `type`, its discriminator, and an `id` of the id grammar (AKASHA-1,
    // Records); a discriminator that is missing or names no form has the one reason `"form"` at the record.
    private func recordReasons(of record: Record, in copy: WorldCopy) -> [ShapeReason] {
        var reasons: [ShapeReason] = []
        if record.type == nil {
            reasons.append(copy.reason(about: record.id, field: "", problem: .form))
        }
        if RecordID(record.id) == nil {
            reasons.append(copy.reason(about: record.id, field: "/id", problem: .form))
        }
        
        return reasons
    }
}
