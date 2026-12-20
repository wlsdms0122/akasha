//
//  Int+BigInteger.swift
//  Akasha
//

extension Int {
    /// The value of `value`, which lies within `Int`'s range.
    init(_ value: BigInteger) {
        guard let value = value.intValue else { preconditionFailure("\(value) is past Int's range") }
        
        self = value
    }
}
