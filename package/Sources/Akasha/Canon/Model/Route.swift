//
//  Route.swift
//  Akasha
//

// A record of type `route`: the least time anyone, or anyone by `means`, takes between two places (AKASHA-4,
// Routes).
struct Route: Equatable {
    // MARK: - Property
    // The route's `a` and `b`, which it joins either way.
    let places: [String]
    let travel: Span
    let means: String?
    let period: Time?
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let first = reader.id(object.required("a", in: reader), of: .place)
        let second = reader.id(object.required("b", in: reader), of: .place)
        let travel = Span(object.required("travel", in: reader), reader: reader)
        let means = reader.string(object.field("means"))
        let period = Time(object.field("period"), reader: reader)
        guard reader.problemCount == start, let first, let second, let travel else { return nil }
        
        self.places = [first, second]
        self.travel = travel
        self.means = means
        self.period = period
    }
    
    // MARK: - Public
    // MARK: - Private
}
