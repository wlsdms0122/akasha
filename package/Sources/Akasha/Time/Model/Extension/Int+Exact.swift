//
//  Int+Exact.swift
//  Akasha
//

/// World time is counted exactly: a result past `Int`'s range throws rather than wraps or traps.
extension Int {
    func adding(_ other: Int) throws(TimeOverflow) -> Int {
        let result = addingReportingOverflow(other)
        guard !result.overflow else { throw TimeOverflow() }
        
        return result.partialValue
    }
    
    func subtracting(_ other: Int) throws(TimeOverflow) -> Int {
        let result = subtractingReportingOverflow(other)
        guard !result.overflow else { throw TimeOverflow() }
        
        return result.partialValue
    }
    
    func multiplied(by other: Int) throws(TimeOverflow) -> Int {
        let result = multipliedReportingOverflow(by: other)
        guard !result.overflow else { throw TimeOverflow() }
        
        return result.partialValue
    }
    
    func negated() throws(TimeOverflow) -> Int {
        try 0.subtracting(self)
    }
    
    /// Rounded toward negative infinity, `divisor` positive.
    func flooredDivision(by divisor: Int) -> Int {
        let quotient = self / divisor
        
        return self % divisor < 0 ? quotient - 1 : quotient
    }
}
