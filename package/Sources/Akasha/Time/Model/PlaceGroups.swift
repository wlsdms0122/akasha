//
//  PlaceGroups.swift
//  Akasha
//

/// Conditions gathered by place, in the order the places first come, each the conjunction of those given for it
/// (`WhereaboutsReader`). Stays at one place that may move share whether another place contains it, so that is read
/// once for the group: (c ∨ a) ∧ (c ∨ b) is c ∨ (a ∧ b).
struct PlaceGroups {
    // MARK: - Property
    private var order: [String] = []
    private var conditions: [String: TimeConstraint] = [:]
    private let limit: Int
    
    /// The places, in the order they first come.
    var places: [String] {
        order
    }
    
    // MARK: - Initializer
    init(limit: Int) {
        self.limit = limit
    }
    
    // MARK: - Public
    /// The groups with `condition` added to the conjunction of `place`.
    func adding(_ condition: TimeConstraint, at place: String) -> PlaceGroups {
        var groups = self
        if let held = conditions[place] {
            groups.conditions[place] = held.and(condition, limit: limit)
        } else {
            groups.order.append(place)
            groups.conditions[place] = condition
        }
        
        return groups
    }
    
    /// The conjunction of the conditions of `place`; `always` for one with none.
    func condition(at place: String) -> TimeConstraint {
        conditions[place] ?? .always
    }
    
    // MARK: - Private
}
