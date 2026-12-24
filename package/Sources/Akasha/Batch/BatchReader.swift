//
//  BatchReader.swift
//  Akasha
//

/// Reads a batch and its operations, each fault of their forms a reason at the shape phase. An operation is read as far
/// as it can be applied, so that the rest of the batch is applied and its records held to their forms as well.
struct BatchReader {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func read(_ value: JSONValue, reasons: inout [ShapeReason]) -> Batch {
        guard case let .object(object) = value else {
            reasons.append(ShapeReason(file: nil, field: "", problem: .form))
            return Batch(rationale: "", operations: [])
        }
        
        reasons += extraReasons(of: object, beyond: ["rationale", "ops"], operation: nil)
        
        var rationale = ""
        switch object["rationale"] {
        case .none:
            reasons.append(ShapeReason(file: nil, field: "/rationale", problem: .missing))
            
        case let .string(text):
            rationale = text
            
        default:
            reasons.append(ShapeReason(file: nil, field: "/rationale", problem: .form))
        }
        
        var operations: [Operation] = []
        var unplaced: [(object: JSONObject, operation: Int)] = []
        switch object["ops"] {
        case .none:
            reasons.append(ShapeReason(file: nil, field: "/ops", problem: .missing))
            
        case let .array(elements) where !elements.isEmpty:
            for (index, element) in elements.enumerated() {
                operations += operation(element, at: index, unplaced: &unplaced, reasons: &reasons).map { [$0] } ?? []
            }
            
        default:
            reasons.append(ShapeReason(file: nil, field: "/ops", problem: .form))
        }
        
        return Batch(rationale: rationale, operations: operations, unplaced: unplaced)
    }
    
    // MARK: - Private
    /// The operation `value` at `index` in `ops`, where it can be applied. Its discriminator is `op`, so one that
    /// lacks it or names no form has the one reason `"form"` at the operation.
    private func operation(
        _ value: JSONValue,
        at index: Int,
        unplaced: inout [(object: JSONObject, operation: Int)],
        reasons: inout [ShapeReason]
    ) -> Operation? {
        guard case let .object(object) = value, case let .string(name) = object["op"],
            name.utf8.elementsEqual("put".utf8) || name.utf8.elementsEqual("delete".utf8)
        else {
            reasons.append(ShapeReason(operation: index, file: nil, field: "", problem: .form))
            return nil
        }
        
        return name.utf8.elementsEqual("put".utf8)
            ? put(object, at: index, unplaced: &unplaced, reasons: &reasons)
            : delete(object, at: index, reasons: &reasons)
    }
    
    private func put(
        _ object: JSONObject,
        at index: Int,
        unplaced: inout [(object: JSONObject, operation: Int)],
        reasons: inout [ShapeReason]
    ) -> Operation? {
        reasons += extraReasons(of: object, beyond: ["op", "record"], operation: index)
        switch object["record"] {
        case .none:
            reasons.append(ShapeReason(operation: index, file: nil, field: "/record", problem: .missing))
            return nil
            
        case let .object(record):
            // Without a string `id` a record has no place in the copy, and is held to its form apart from it.
            guard let placed = Record(record) else {
                unplaced.append((object: record, operation: index))
                return nil
            }
            
            return .put(placed, index: index)
            
        default:
            reasons.append(ShapeReason(operation: index, file: nil, field: "/record", problem: .form))
            return nil
        }
    }
    
    private func delete(_ object: JSONObject, at index: Int, reasons: inout [ShapeReason]) -> Operation? {
        reasons += extraReasons(of: object, beyond: ["op", "id"], operation: index)
        switch object["id"] {
        case .none:
            reasons.append(ShapeReason(operation: index, file: nil, field: "/id", problem: .missing))
            return nil
            
        case let .string(id):
            return .delete(id, index: index)
            
        default:
            reasons.append(ShapeReason(operation: index, file: nil, field: "/id", problem: .form))
            return nil
        }
    }
    
    private func extraReasons(of object: JSONObject, beyond names: [String], operation: Int?) -> [ShapeReason] {
        object.members
            .filter { member in !names.contains { $0.utf8.elementsEqual(member.name.utf8) } }
            .map { member in
                ShapeReason(
                    operation: operation,
                    file: nil,
                    field: JSONPointer().appending(member.name).text,
                    problem: .extra
                )
            }
    }
}
