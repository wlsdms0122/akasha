//
//  ReasonOrder.swift
//  Akasha
//

/// The order refusals are written in: reasons by their fields in the order of their table, a string in ascending code
/// point order, a number by value, an array element by element, `null` before any value.
struct ReasonOrder {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    /// `reasons` in order, each once.
    func arrange<Reason: PhaseReason>(_ reasons: [Reason]) -> [Reason] {
        var arranged: [Reason] = []
        let sorted = reasons.sorted { precedes(.array($0.members.map(\.value)), .array($1.members.map(\.value))) }
        for reason in sorted where arranged.last != reason {
            arranged.append(reason)
        }
        
        return arranged
    }
    
    func precedes(_ left: JSONValue, _ right: JSONValue) -> Bool {
        order(left, right) < 0
    }
    
    // MARK: - Private
    /// The order leaves values of two kinds, a truth or an object, to no rule; this one keeps them apart by kind,
    /// `false` before `true`, and an object by its members in order, each by its name and then its value.
    private func order(_ left: JSONValue, _ right: JSONValue) -> Int {
        switch (left, right) {
        case let (.bool(left), .bool(right)):
            return left == right ? 0 : left ? 1 : -1
            
        case let (.number(left), .number(right)):
            return left < right ? -1 : left == right ? 0 : 1
            
        case let (.string(left), .string(right)):
            return left.utf8.lexicographicallyPrecedes(right.utf8) ? -1 : left.utf8.elementsEqual(right.utf8) ? 0 : 1
            
        case let (.array(left), .array(right)):
            return order(left, right)
            
        case let (.object(left), .object(right)):
            return order(left.members.map(pair), right.members.map(pair))
            
        default:
            return rank(left) - rank(right)
        }
    }
    
    private func order(_ left: [JSONValue], _ right: [JSONValue]) -> Int {
        for (leftElement, rightElement) in zip(left, right) {
            let order = order(leftElement, rightElement)
            guard order == 0 else { return order }
        }
        
        return left.count < right.count ? -1 : left.count == right.count ? 0 : 1
    }
    
    private func pair(_ member: JSONMember) -> JSONValue {
        .array([.string(member.name), member.value])
    }
    
    private func rank(_ value: JSONValue) -> Int {
        switch value {
        case .null:
            return 0
            
        case .bool:
            return 1
            
        case .number:
            return 2
            
        case .string:
            return 3
            
        case .array:
            return 4
            
        case .object:
            return 5
        }
    }
}
