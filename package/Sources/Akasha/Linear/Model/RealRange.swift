//
//  RealRange.swift
//  Akasha
//

/// The values a term takes under linear bounds, an interval of the reals, as they are convex: from its least to its
/// most, each approached only where its `delta` is not zero and `nil` where unbounded.
struct RealRange: Equatable {
    // MARK: - Property
    let least: DeltaRational?
    let most: DeltaRational?
    
    // MARK: - Initializer
    init(least: DeltaRational?, most: DeltaRational?) {
        self.least = least
        self.most = most
    }
    
    // MARK: - Public
    // MARK: - Private
}
