//
//  BigInteger.swift
//  Akasha
//

/// An integer of any size. A value within `Int`'s range is held as an `Int`; any other as a sign and a magnitude of
/// 32-bit words, the least significant first, with no leading zero word.
struct BigInteger: Hashable, Comparable, SignedNumeric, ExpressibleByIntegerLiteral, CustomStringConvertible {
    // MARK: - Property
    static let zero = BigInteger(0)
    static let one = BigInteger(1)
    
    private let storage: Storage
    
    /// The value where it lies within `Int`'s range, `nil` elsewhere.
    var intValue: Int? {
        guard case let .small(value) = storage else { return nil }
        
        return value
    }
    
    /// -1, 0 or 1, as the value is negative, zero or positive.
    var signum: Int {
        switch storage {
        case let .small(value):
            return value.signum()
            
        case let .large(isNegative, _):
            return isNegative ? -1 : 1
        }
    }
    
    var isZero: Bool {
        storage == .small(0)
    }
    
    var magnitude: BigInteger {
        signum < 0 ? -self : self
    }
    
    var description: String {
        guard case let .large(isNegative, magnitude) = storage else { return String(intValue ?? 0) }
        
        var digits: [String] = []
        var rest = magnitude
        while !rest.isEmpty {
            let (quotient, remainder) = Self.dividing(rest, byWord: 1_000_000_000)
            digits.append(String(remainder))
            rest = quotient
        }
        let padded = digits.dropLast().map { String(repeating: "0", count: 9 - $0.count) + $0 }
        
        return (isNegative ? "-" : "") + (digits.last ?? "0") + padded.reversed().joined()
    }
    
    // MARK: - Initializer
    init(_ value: Int) {
        self.storage = .small(value)
    }
    
    init(integerLiteral value: Int) {
        self.init(value)
    }
    
    init?<Source: BinaryInteger>(exactly source: Source) {
        if let value = Int(exactly: source) {
            self.init(value)
            return
        }
        
        var magnitude: [UInt32] = []
        for word in source.magnitude.words {
            let value = UInt64(word)
            magnitude.append(contentsOf: [UInt32(truncatingIfNeeded: value), UInt32(truncatingIfNeeded: value >> 32)])
        }
        self.init(isNegative: source < 0, magnitude: magnitude)
    }
    
    private init(isNegative: Bool, magnitude: [UInt32]) {
        let words = Self.trimmed(magnitude)
        guard words.count <= 2 else {
            self.storage = .large(isNegative: isNegative, magnitude: words)
            return
        }
        
        let value = words.enumerated().reduce(UInt64(0)) { $0 | UInt64($1.element) << (32 * UInt64($1.offset)) }
        if !isNegative, value <= UInt64(Int.max) {
            self.storage = .small(Int(value))
        } else if isNegative, value <= UInt64(Int.max) + 1 {
            self.storage = .small(Int(truncatingIfNeeded: 0 &- value))
        } else {
            self.storage = .large(isNegative: isNegative, magnitude: words)
        }
    }
    
    // MARK: - Public
    static func < (lhs: BigInteger, rhs: BigInteger) -> Bool {
        if case let .small(left) = lhs.storage, case let .small(right) = rhs.storage {
            return left < right
        }
        guard lhs.isNegative == rhs.isNegative else { return lhs.isNegative }
        
        let order = compare(lhs.words, rhs.words)
        
        return lhs.isNegative ? order > 0 : order < 0
    }
    
    static func + (lhs: BigInteger, rhs: BigInteger) -> BigInteger {
        if case let .small(left) = lhs.storage, case let .small(right) = rhs.storage {
            let (sum, overflow) = left.addingReportingOverflow(right)
            if !overflow {
                return BigInteger(sum)
            }
        }
        guard lhs.isNegative != rhs.isNegative else {
            return BigInteger(isNegative: lhs.isNegative, magnitude: add(lhs.words, rhs.words))
        }
        
        let order = compare(lhs.words, rhs.words)
        guard order != 0 else { return zero }
        
        return order > 0
            ? BigInteger(isNegative: lhs.isNegative, magnitude: subtract(lhs.words, rhs.words))
            : BigInteger(isNegative: rhs.isNegative, magnitude: subtract(rhs.words, lhs.words))
    }
    
    static prefix func - (operand: BigInteger) -> BigInteger {
        if case let .small(value) = operand.storage, value != Int.min {
            return BigInteger(-value)
        }
        
        return BigInteger(isNegative: !operand.isNegative && !operand.isZero, magnitude: operand.words)
    }
    
    static func - (lhs: BigInteger, rhs: BigInteger) -> BigInteger {
        if case let .small(left) = lhs.storage, case let .small(right) = rhs.storage {
            let (difference, overflow) = left.subtractingReportingOverflow(right)
            if !overflow {
                return BigInteger(difference)
            }
        }
        
        return lhs + -rhs
    }
    
    static func *= (lhs: inout BigInteger, rhs: BigInteger) {
        lhs = lhs * rhs
    }
    
    /// The quotient rounded toward zero; `rhs` is not zero.
    static func / (lhs: BigInteger, rhs: BigInteger) -> BigInteger {
        lhs.quotientAndRemainder(dividingBy: rhs).quotient
    }
    
    /// The remainder of `/`, which has the sign of `lhs`.
    static func % (lhs: BigInteger, rhs: BigInteger) -> BigInteger {
        lhs.quotientAndRemainder(dividingBy: rhs).remainder
    }
    
    static func * (lhs: BigInteger, rhs: BigInteger) -> BigInteger {
        if case let .small(left) = lhs.storage, case let .small(right) = rhs.storage {
            let (product, overflow) = left.multipliedReportingOverflow(by: right)
            if !overflow {
                return BigInteger(product)
            }
        }
        
        return BigInteger(isNegative: lhs.isNegative != rhs.isNegative, magnitude: multiply(lhs.words, rhs.words))
    }
    
    /// The quotient rounded toward zero and the remainder, which has the sign of this value; `divisor` is not zero.
    func quotientAndRemainder(dividingBy divisor: BigInteger) -> (quotient: BigInteger, remainder: BigInteger) {
        precondition(!divisor.isZero, "division by zero")
        if case let .small(left) = storage, case let .small(right) = divisor.storage, left != Int.min || right != -1 {
            return (BigInteger(left / right), BigInteger(left % right))
        }
        
        let (quotient, remainder) = Self.divide(words, divisor.words)
        
        return (
            BigInteger(isNegative: isNegative != divisor.isNegative, magnitude: quotient),
            BigInteger(isNegative: isNegative, magnitude: remainder)
        )
    }
    
    /// The quotient rounded toward negative infinity; `divisor` is positive.
    func flooredDivision(by divisor: BigInteger) -> BigInteger {
        let (quotient, remainder) = quotientAndRemainder(dividingBy: divisor)
        
        return remainder.signum < 0 ? quotient - .one : quotient
    }
    
    /// The greatest common divisor of the magnitudes, zero where both are zero.
    static func gcd(_ first: BigInteger, _ second: BigInteger) -> BigInteger {
        var (larger, smaller) = (first.magnitude, second.magnitude)
        while !smaller.isZero {
            (larger, smaller) = (smaller, larger.quotientAndRemainder(dividingBy: smaller).remainder)
        }
        
        return larger
    }
    
    // MARK: - Private
    private enum Storage: Hashable {
        case small(Int)
        case large(isNegative: Bool, magnitude: [UInt32])
    }
    
    private var isNegative: Bool {
        signum < 0
    }
    
    /// The magnitude as words, the least significant first, none for zero.
    private var words: [UInt32] {
        switch storage {
        case let .small(value):
            let magnitude = UInt64(value.magnitude)
            
            return Self.trimmed([UInt32(truncatingIfNeeded: magnitude), UInt32(truncatingIfNeeded: magnitude >> 32)])
            
        case let .large(_, magnitude):
            return magnitude
        }
    }
    
    private static func trimmed(_ words: [UInt32]) -> [UInt32] {
        var words = words
        while words.last == 0 {
            words.removeLast()
        }
        
        return words
    }
    
    /// -1, 0 or 1, as the first magnitude is less than, equal to or greater than the second.
    private static func compare(_ first: [UInt32], _ second: [UInt32]) -> Int {
        guard first.count == second.count else { return first.count < second.count ? -1 : 1 }
        
        for index in stride(from: first.count - 1, through: 0, by: -1) where first[index] != second[index] {
            return first[index] < second[index] ? -1 : 1
        }
        
        return 0
    }
    
    private static func add(_ first: [UInt32], _ second: [UInt32]) -> [UInt32] {
        var result: [UInt32] = []
        var carry: UInt64 = 0
        for index in 0..<max(first.count, second.count) {
            let sum = UInt64(index < first.count ? first[index] : 0) + UInt64(index < second.count ? second[index] : 0)
                + carry
            result.append(UInt32(truncatingIfNeeded: sum))
            carry = sum >> 32
        }
        result.append(UInt32(carry))
        
        return trimmed(result)
    }
    
    /// The first magnitude less the second, which is not greater.
    private static func subtract(_ first: [UInt32], _ second: [UInt32]) -> [UInt32] {
        var result: [UInt32] = []
        var borrow: Int64 = 0
        for index in 0..<first.count {
            var difference = Int64(first[index]) - Int64(index < second.count ? second[index] : 0) - borrow
            borrow = difference < 0 ? 1 : 0
            difference += borrow << 32
            result.append(UInt32(difference))
        }
        
        return trimmed(result)
    }
    
    private static func multiply(_ first: [UInt32], _ second: [UInt32]) -> [UInt32] {
        guard !first.isEmpty, !second.isEmpty else { return [] }
        
        var result = [UInt32](repeating: 0, count: first.count + second.count)
        for (outer, factor) in first.enumerated() {
            var carry: UInt64 = 0
            for (inner, word) in second.enumerated() {
                let product = UInt64(factor) * UInt64(word) + UInt64(result[outer + inner]) + carry
                result[outer + inner] = UInt32(truncatingIfNeeded: product)
                carry = product >> 32
            }
            result[outer + second.count] = UInt32(carry)
        }
        
        return trimmed(result)
    }
    
    private static func dividing(
        _ dividend: [UInt32],
        byWord divisor: UInt32
    ) -> (quotient: [UInt32], remainder: UInt32) {
        var quotient = [UInt32](repeating: 0, count: dividend.count)
        var remainder: UInt64 = 0
        for index in stride(from: dividend.count - 1, through: 0, by: -1) {
            let current = remainder << 32 | UInt64(dividend[index])
            quotient[index] = UInt32(current / UInt64(divisor))
            remainder = current % UInt64(divisor)
        }
        
        return (trimmed(quotient), UInt32(remainder))
    }
    
    /// The quotient and remainder of two magnitudes, the divisor not zero, by long division in base 2^32 (Knuth,
    /// algorithm D).
    private static func divide(_ dividend: [UInt32], _ divisor: [UInt32]) -> (quotient: [UInt32], remainder: [UInt32]) {
        guard compare(dividend, divisor) >= 0 else { return ([], dividend) }
        guard divisor.count > 1 else {
            let (quotient, remainder) = dividing(dividend, byWord: divisor[0])
            
            return (quotient, trimmed([remainder]))
        }
        
        let count = divisor.count
        let shift = UInt64(divisor[count - 1].leadingZeroBitCount)
        let normalizedDivisor = shifted(divisor, by: shift, count: count)
        var remainder = shifted(dividend, by: shift, count: dividend.count + 1)
        var quotient = [UInt32](repeating: 0, count: dividend.count - count + 1)
        let base: UInt64 = 1 << 32
        let top = UInt64(normalizedDivisor[count - 1])
        let next = UInt64(normalizedDivisor[count - 2])
        for position in stride(from: dividend.count - count, through: 0, by: -1) {
            let leading = UInt64(remainder[position + count]) << 32 | UInt64(remainder[position + count - 1])
            var estimate = leading / top
            var estimateRemainder = leading % top
            while estimate >= base
                || estimate * next > (estimateRemainder << 32 | UInt64(remainder[position + count - 2])) {
                estimate -= 1
                estimateRemainder += top
                if estimateRemainder >= base {
                    break
                }
            }
            var borrow: Int64 = 0
            for index in 0..<count {
                let product = estimate * UInt64(normalizedDivisor[index])
                let difference = Int64(remainder[index + position]) - borrow - Int64(product & 0xFFFF_FFFF)
                remainder[index + position] = UInt32(truncatingIfNeeded: difference)
                borrow = Int64(product >> 32) - (difference >> 32)
            }
            let difference = Int64(remainder[position + count]) - borrow
            remainder[position + count] = UInt32(truncatingIfNeeded: difference)
            if difference < 0 {
                estimate -= 1
                var carry: UInt64 = 0
                for index in 0..<count {
                    let sum = UInt64(remainder[index + position]) + UInt64(normalizedDivisor[index]) + carry
                    remainder[index + position] = UInt32(truncatingIfNeeded: sum)
                    carry = sum >> 32
                }
                remainder[position + count] = remainder[position + count] &+ UInt32(truncatingIfNeeded: carry)
            }
            quotient[position] = UInt32(estimate)
        }
        
        return (trimmed(quotient), trimmed(shiftedRight(Array(remainder.prefix(count)), by: shift)))
    }
    
    /// The magnitude moved `shift` bits up, below 32, in `count` words.
    private static func shifted(_ words: [UInt32], by shift: UInt64, count: Int) -> [UInt32] {
        var result = [UInt32](repeating: 0, count: count)
        var carry: UInt32 = 0
        for (index, word) in words.enumerated() {
            result[index] = word << UInt32(shift) | carry
            carry = shift == 0 ? 0 : word >> UInt32(32 - shift)
        }
        if words.count < count {
            result[words.count] = carry
        }
        
        return result
    }
    
    /// The magnitude moved `shift` bits down, below 32.
    private static func shiftedRight(_ words: [UInt32], by shift: UInt64) -> [UInt32] {
        guard shift > 0 else { return words }
        
        return words.indices.map { index in
            let high = index + 1 < words.count ? words[index + 1] << UInt32(32 - shift) : 0
            
            return words[index] >> UInt32(shift) | high
        }
    }
}

