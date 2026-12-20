//
//  SpanKey.swift
//  Akasha
//

/// One key of a span as granules of a chain unit: a cycle's key counts `per` granules of its unit for each cycle.
struct SpanKey: Equatable {
    // MARK: - Property
    let level: Int
    let count: BigInteger
    
    // MARK: - Initializer
    init(level: Int, count: BigInteger) {
        self.level = level
        self.count = count
    }
    
    // MARK: - Public
    // MARK: - Private
}
