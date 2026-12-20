//
//  JSONNumber.swift
//  Akasha
//

struct JSONNumber: Comparable, Sendable {
    // MARK: - Property
    /// The largest integer a JSON value holds, 2^53 - 1, so that every integer is exact in an IEEE double.
    private static let largestInteger = 9_007_199_254_740_991
    /// A world keeps a number as text without an exponent, and SQLite holds a text of at most 10^9 bytes, its default
    /// SQLITE_MAX_LENGTH; RFC 8259 lets a reader limit the range of numbers.
    private static let longestForm = 1_000_000_000
    
    /// The value is -1 (where negative) times `digits` read as a decimal integer times 10 to the `exponent`. The digits
    /// are ASCII, with no leading or trailing zero and none for 0, so one value has one set of parts.
    let isNegative: Bool
    let digits: [UInt8]
    let exponent: Int
    /// The value, where it was written as an integer: without a fraction or an exponent, within the largest integer.
    let integer: Int?
    
    // MARK: - Initializer
    /// `text` is of the number grammar of RFC 8259; the parser holds it to that.
    init?(text: ArraySlice<UInt8>) {
        var index = text.startIndex
        let isNegative = text.first == UInt8(ascii: "-")
        if isNegative {
            index += 1
        }
        
        var significand: [UInt8] = []
        while index < text.endIndex, JSONNumber.isDigit(text[index]) {
            significand.append(text[index])
            index += 1
        }
        
        var fractionCount = 0
        if index < text.endIndex, text[index] == UInt8(ascii: ".") {
            index += 1
            while index < text.endIndex, JSONNumber.isDigit(text[index]) {
                significand.append(text[index])
                fractionCount += 1
                index += 1
            }
        }
        
        var written = 0
        var exponentSign = 1
        let hasExponent = index < text.endIndex
        if hasExponent {
            index += 1
            exponentSign = text[index] == UInt8(ascii: "-") ? -1 : 1
            if text[index] == UInt8(ascii: "-") || text[index] == UInt8(ascii: "+") {
                index += 1
            }
            // Past the longest form the value is out of range whatever the digits, so the count stops there.
            for digit in text[index...] {
                written = min(written * 10 + Int(digit - UInt8(ascii: "0")), JSONNumber.longestForm + 1)
            }
        }
        
        self.init(
            isNegative: isNegative,
            significand: significand,
            exponent: exponentSign * written - fractionCount,
            isWrittenAsInteger: fractionCount == 0 && !hasExponent
        )
        guard digits.count + abs(exponent) <= JSONNumber.longestForm else { return nil }
    }
    
    init(_ integer: Int) {
        self.init(
            isNegative: integer < 0,
            significand: Array(String(integer.magnitude).utf8),
            exponent: 0,
            isWrittenAsInteger: true
        )
    }
    
    init(_ integer: BigInteger) {
        self.init(
            isNegative: integer.signum < 0,
            significand: Array(integer.magnitude.description.utf8),
            exponent: 0,
            isWrittenAsInteger: true
        )
    }
    
    private init(isNegative: Bool, significand: [UInt8], exponent: Int, isWrittenAsInteger: Bool) {
        let zero = UInt8(ascii: "0")
        var digits = Array(significand.drop { $0 == zero })
        let trailing = digits.reversed().prefix { $0 == zero }.count
        digits.removeLast(trailing)
        
        self.isNegative = isNegative && !digits.isEmpty
        self.digits = digits
        self.exponent = digits.isEmpty ? 0 : exponent + trailing
        self.integer = isWrittenAsInteger
            ? JSONNumber.integer(isNegative: self.isNegative, digits: digits, exponent: self.exponent)
            : nil
    }
    
    // MARK: - Lifecycle
    static func == (lhs: JSONNumber, rhs: JSONNumber) -> Bool {
        lhs.isNegative == rhs.isNegative && lhs.digits == rhs.digits && lhs.exponent == rhs.exponent
    }
    
    /// By value.
    static func < (lhs: JSONNumber, rhs: JSONNumber) -> Bool {
        guard lhs.isNegative == rhs.isNegative else { return lhs.isNegative }
        
        return lhs.isNegative ? rhs.isSmaller(than: lhs) : lhs.isSmaller(than: rhs)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Whether the magnitude is less than `other`'s. The first digit is never 0, so the place of the first digit
    /// orders two magnitudes, and digits in the same places order them as text, a shorter one being followed by zeros.
    private func isSmaller(than other: JSONNumber) -> Bool {
        guard !digits.isEmpty, !other.digits.isEmpty else { return digits.isEmpty && !other.digits.isEmpty }
        
        let place = digits.count + exponent
        let otherPlace = other.digits.count + other.exponent
        guard place == otherPlace else { return place < otherPlace }
        
        return digits.lexicographicallyPrecedes(other.digits)
    }
    
    private static func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
    }
    
    private static func integer(isNegative: Bool, digits: [UInt8], exponent: Int) -> Int? {
        // 2^53 - 1 has 16 digits, so a longer integer is out of range and the sum below never overflows.
        guard exponent >= 0, digits.count + exponent <= 16 else { return nil }
        
        var magnitude = 0
        for digit in digits {
            magnitude = magnitude * 10 + Int(digit - UInt8(ascii: "0"))
        }
        for _ in 0..<exponent {
            magnitude *= 10
        }
        guard magnitude <= largestInteger else { return nil }
        
        return isNegative ? -magnitude : magnitude
    }
}
