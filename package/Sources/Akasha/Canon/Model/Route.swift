//
//  Route.swift
//  Akasha
//

/// A record of type `route`: the least time anyone, or anyone by `means`, takes between two places (AKASHA-11,
/// Routes).
struct Route: Equatable {
    // MARK: - Property
    /// The route's `a` and `b`, which it joins either way.
    let places: [String]
    let travel: SpanRange
    let means: String?
    let period: Time?
    /// The branches it holds in, every branch where `nil` (AKASHA-9).
    let branches: [String]?
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let first = reader.id(object.required("a", in: reader), of: .place)
        let second = reader.id(object.required("b", in: reader), of: .place)
        let travel = SpanRange(object.required("travel", in: reader), reader: reader)
        let means = reader.string(object.field("means"))
        let period = Time(object.field("period"), reader: reader)
        let branches = reader.branches(object.field("branches"))
        guard reader.problemCount == start, let first, let second, let travel else { return nil }
        
        self.places = [first, second]
        self.travel = travel
        self.means = means
        self.period = period
        self.branches = branches
    }
    
    // MARK: - Public
    /// Whether it holds in `branch` (AKASHA-9, What holds in a branch); `nil` is the one branch of a world without
    /// branches.
    func holds(in branch: String?) -> Bool {
        guard let branch else { return true }
        
        return branches?.contains(branch) ?? true
    }
    
    // MARK: - Private
}
