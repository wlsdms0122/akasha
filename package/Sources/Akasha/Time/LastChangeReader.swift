//
//  LastChangeReader.swift
//  Akasha
//

/// Reads, for a statement of a minimal conflicting set, what the records but the statement give each fluent its
/// proposition reads: each change that is the fluent's last at or before the instant it is read at in some history
/// they allow, and whether no change is. A proposition reads the fluent of a `fluent`, the knowing or believing of a
/// `knows` or `believes` with an `entity`, each itself or inside `not` and `in`, and, inside a `knows` of a
/// proposition, knowing the event it is a `did` of and what it reads, as what is known holds.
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
            for (proposition, object, readIn) in fluents(of: holds, written: written, in: branch) {
                readsFluent = true
                guard let reading = reading(of: proposition, written: object, in: readIn) else { continue }
                
                if !readings.contains(reading) {
                    readings.append(reading)
                }
            }
        }
        
        return readsFluent ? readings : nil
    }
    
    // MARK: - Private
    /// The reading of the fluent of a `fluent`, or the knowing or believing of a `knows` or `believes`, whose object
    /// `written` holds its `stage` and `at`.
    private func reading(of proposition: Proposition, written: JSONObject, in branch: String?) -> FluentReading? {
        guard
            let at = written["at"],
            let naming = naming(of: proposition, written: written),
            let lastChanges = reader.lastChanges(of: proposition, in: branch)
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
            naming: naming,
            stage: written["stage"],
            at: at,
            branch: branch,
            changes: changes,
            isInitial: isInitial
        )
    }
    
    /// The members that name the fluent: the fluent without its value, or the entity with the event's id or the
    /// proposition, as `written` writes it in `that`.
    private func naming(of proposition: Proposition, written: JSONObject) -> [JSONMember]? {
        switch proposition {
        case let .fluent(fluent, _, _):
            return [JSONMember(name: "fluent", value: fluent.key.json)]
            
        case let .knows(entity?, _, .event(event), _, _):
            return [
                JSONMember(name: "entity", value: .string(entity)),
                JSONMember(name: "knows", value: .string(event))
            ]
            
        case let .knows(entity?, _, .proposition, _, _):
            return written["that"].map { known in
                [JSONMember(name: "entity", value: .string(entity)), JSONMember(name: "knows", value: known)]
            }
            
        case let .believes(entity?, _, _, _, _):
            return written["that"].map { believed in
                [JSONMember(name: "entity", value: .string(entity)), JSONMember(name: "believes", value: believed)]
            }
            
        default:
            return nil
        }
    }
    
    /// The propositions `proposition` holds that read a fluent, each with its object as the statement writes it,
    /// which holds its `stage` and `at`, and the branch it is read in, in the order it holds them. Inside a `knows` of
    /// a `did`, knowing the event is a `knows` of the event at the same instant.
    private func fluents(
        of proposition: Proposition,
        written: JSONValue,
        in branch: String?
    ) -> [(Proposition, JSONObject, String?)] {
        guard case let .object(object) = written else { return [] }
        
        switch proposition {
        case .fluent:
            return [(proposition, object, branch)]
            
        case let .not(inner):
            return object["not"].map { fluents(of: inner, written: $0, in: branch) } ?? []
            
        case let .holdsIn(named, inner):
            return object["holds"].map { fluents(of: inner, written: $0, in: named) } ?? []
            
        case let .knows(entity?, stage, knowledge, at, except):
            guard case let .object(knows)? = object["knows"] else { return [] }
            
            var read = [(proposition, knows, branch)]
            guard case let .proposition(known) = knowledge else { return read }
            
            if case let .did(_, _, event, _) = known {
                let knowing = Proposition.knows(
                    entity: entity,
                    stage: stage,
                    knowledge: .event(event),
                    at: at,
                    except: except
                )
                read.append((knowing, knows, branch))
            }
            
            return read + (knows["that"].map { fluents(of: known, written: $0, in: branch) } ?? [])
            
        case .believes(_?, _, _, _, _):
            guard case let .object(believes)? = object["believes"] else { return [] }
            
            return [(proposition, believes, branch)]
            
        default:
            return []
        }
    }
}
