//
//  PersonalReading.swift
//  Akasha
//

/// The personal times a node may have in a stage's reading: one alternative for each stretch of the reading it may lie
/// before, after or inside, the atoms placing it there. Inside a lived stretch its personal time lies between those at
/// the stretch's start and end, and `stretch` is the stretch.
struct PersonalReading {
    // MARK: - Property
    let alternatives: [(point: PersonalPoint, atoms: [TimeAtom], stretch: LivedStretchOrigins?)]
    
    // MARK: - Initializer
    init(alternatives: [(point: PersonalPoint, atoms: [TimeAtom], stretch: LivedStretchOrigins?)]) {
        self.alternatives = alternatives
    }
    
    // MARK: - Public
    // MARK: - Private
}
