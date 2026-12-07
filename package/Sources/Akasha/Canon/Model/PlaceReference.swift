//
//  PlaceReference.swift
//  Akasha
//

/// A place an event refers to, with the instants the reference holds (`Event.placeReferences(id:)`).
struct PlaceReference: Equatable {
    // MARK: - Property
    let place: String
    let span: Moment
    
    // MARK: - Initializer
    init(place: String, span: Moment) {
        self.place = place
        self.span = span
    }
    
    // MARK: - Public
    // MARK: - Private
}
