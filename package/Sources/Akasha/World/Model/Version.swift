//
//  Version.swift
//  Akasha
//

struct Version: Comparable {
    // MARK: - Property
    /// Each number in decimal without a leading zero, unbounded as the grammar is, so they compare by length first.
    let major: String
    let minor: String
    let patch: String
    
    var text: String {
        "\(major).\(minor).\(patch)"
    }
    
    // MARK: - Initializer
    init(major: Int, minor: Int, patch: Int) {
        self.major = String(major)
        self.minor = String(minor)
        self.patch = String(patch)
    }
    
    init?(_ text: String) {
        let numbers = text.split(separator: ".", omittingEmptySubsequences: false)
        guard numbers.count == 3, numbers.allSatisfy({ Version.isNumber($0) }) else { return nil }
        
        self.major = String(numbers[0])
        self.minor = String(numbers[1])
        self.patch = String(numbers[2])
    }
    
    // MARK: - Lifecycle
    static func < (lhs: Version, rhs: Version) -> Bool {
        let major = lhs.order(lhs.major, rhs.major)
        guard major == 0 else { return major < 0 }
        
        let minor = lhs.order(lhs.minor, rhs.minor)
        guard minor == 0 else { return minor < 0 }
        
        return lhs.order(lhs.patch, rhs.patch) < 0
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func isNumber(_ text: Substring) -> Bool {
        let digits = Array(text.utf8)
        guard let first = digits.first else { return false }
        guard digits.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }) else { return false }
        
        return first != UInt8(ascii: "0") || digits.count == 1
    }
    
    private func order(_ left: String, _ right: String) -> Int {
        guard left.utf8.count == right.utf8.count else { return left.utf8.count < right.utf8.count ? -1 : 1 }
        
        return left.utf8.lexicographicallyPrecedes(right.utf8) ? -1 : left == right ? 0 : 1
    }
}
