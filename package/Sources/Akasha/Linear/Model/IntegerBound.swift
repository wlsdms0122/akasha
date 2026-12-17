//
//  IntegerBound.swift
//  Akasha
//

/// An integer bound on a quantity over a set: as a least, the greatest integer no value is below; as a most, the
/// least integer no value is above. Strict where no value of the set equals it.
struct IntegerBound: Hashable {
    // MARK: - Property
    let value: BigInteger
    let isStrict: Bool
    
    // MARK: - Initializer
    init(value: BigInteger, isStrict: Bool) {
        self.value = value
        self.isStrict = isStrict
    }
    
    // MARK: - Public
    // MARK: - Private
}

