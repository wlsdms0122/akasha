//
//  LastChangeReader.swift
//  Akasha
//

/// Reads, for a statement of a minimal conflicting set, what the records but the statement give each `attribute` or
/// `relation` fluent its proposition reads, itself or inside `not` and `in`: each change that is the fluent's last at
/// or before the instant it is read at in some history they allow, and whether no change is.
struct LastChangeReader {
    // MARK: - Property
    private let reader: RecordTimeReader
    /// Whether some placement meets the constraints of the records the statement is read against and these.
    private let allows: ([TimeConstraint]) -> Bool
    
    // MARK: - Initializer
    init(reader: RecordTimeReader, allows: @escaping ([TimeConstraint]) -> Bool) {
        self.reader = reader
        self.allows = allows
    }
    
    // MARK: - Public
    /// One reading for each fluent the proposition `holds`, as the statement writes it, reads in each branch of
    /// `branches`, `nil` alone in a world without branches; `nil` where it reads none. A fluent whose last changes
    /// are not read, or that no history the records allow reads, has no reading.
    func readings(of holds: Proposition, written: JSONValue, in branches: [String?]) -> [FluentReading]? {
        var readings: [FluentReading] = []
        var readsFluent = false
        for branch in branches {
            for (fluent, stage, at, object, readIn) in fluents(of: holds, written: written, in: branch) {
                readsFluent = true
                guard let reading = reading(of: fluent, stage: stage, at: at, written: object, in: readIn) else {
                    continue
                }
                
                if !readings.contains(reading) {
                    readings.append(reading)
                }
            }
        }
        
        return readsFluent ? readings : nil
    }
    
    // MARK: - Private
    private func reading(
        of fluent: Fluent,
        stage: String?,
        at moment: Moment,
        written: JSONObject,
        in branch: String?
    ) -> FluentReading? {
        guard
            let at = written["at"],
            let lastChanges = reader.lastChanges(of: fluent, stage: stage, at: moment, in: branch)
        else {
            return nil
        }
        
        var changes: [RecordValue] = []
        var isInitial = false
        for last in lastChanges where last.cases.contains(where: allows) {
            if let change = last.change {
                changes.append(change)
            } else {
                isInitial = true
            }
        }
        guard !changes.isEmpty || isInitial else { return nil }
        
        return FluentReading(
            fluent: fluent.key.json,
            stage: written["stage"],
            at: at,
            branch: branch,
            changes: changes,
            isInitial: isInitial
        )
    }
    
    /// The `fluent` propositions `proposition` holds, itself or inside `not` and `in`, each with its object as the
    /// statement writes it and the branch it is read in, in the order it holds them.
    private func fluents(
        of proposition: Proposition,
        written: JSONValue,
        in branch: String?
    ) -> [(Fluent, String?, Moment, JSONObject, String?)] {
        guard case let .object(object) = written else { return [] }
        
        switch proposition {
        case let .fluent(fluent, stage, at):
            return [(fluent, stage, at, object, branch)]
            
        case let .not(inner):
            return object["not"].map { fluents(of: inner, written: $0, in: branch) } ?? []
            
        case let .holdsIn(named, inner):
            return object["holds"].map { fluents(of: inner, written: $0, in: named) } ?? []
            
        default:
            return []
        }
    }
}
