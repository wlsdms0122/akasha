//
//  Deferred.swift
//  Akasha
//

/// A value made where it is first read, and once.
final class Deferred<Value> {
    // MARK: - Property
    var value: Value {
        if let made {
            return made
        }
        
        let value = make()
        made = value
        
        return value
    }
    
    private let make: () -> Value
    private var made: Value?
    
    // MARK: - Initializer
    init(_ make: @escaping () -> Value) {
        self.make = make
    }
    
    // MARK: - Public
    // MARK: - Private
}
