//
//  Modality.swift
//  Akasha
//

/// Whether something holds of a pair of stays: `sure`, necessarily, in every history, and `maybe`, possibly, in some.
/// As the bounds read it, `sure` may miss what holds in each, and `maybe` may give what holds in none.
struct Modality {
    // MARK: - Property
    let sure: Bool
    let maybe: Bool
    
    // MARK: - Initializer
    init(sure: Bool, maybe: Bool) {
        self.sure = sure
        self.maybe = maybe
    }
    
    // MARK: - Public
    func and(_ other: Modality) -> Modality {
        Modality(sure: sure && other.sure, maybe: maybe && other.maybe)
    }
    
    func or(_ other: Modality) -> Modality {
        Modality(sure: sure || other.sure, maybe: maybe || other.maybe)
    }
    
    // MARK: - Private
}
