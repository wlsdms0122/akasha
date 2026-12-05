//
//  RecordID.swift
//  Akasha
//

struct RecordID: Hashable {
    // MARK: - Property
    /// An export names a record's file after its id; these are the device names Windows does not allow as a file
    /// name, with or without an extension.
    private static let deviceNames = Set(["con", "prn", "aux", "nul"] + (1...9).flatMap { ["com\($0)", "lpt\($0)"] })
    /// A file name of 255 bytes, less room for `.json`.
    private static let longestID = 200
    
    let text: String
    
    // MARK: - Initializer
    init?(_ text: String) {
        let letter = UInt8(ascii: "a")...UInt8(ascii: "z")
        let digit = UInt8(ascii: "0")...UInt8(ascii: "9")
        let symbol = [UInt8(ascii: "_"), UInt8(ascii: "-")]
        let bytes = Array(text.utf8)
        guard let first = bytes.first, letter.contains(first), bytes.count <= RecordID.longestID else { return nil }
        guard bytes.allSatisfy({ letter.contains($0) || digit.contains($0) || symbol.contains($0) }) else { return nil }
        guard !RecordID.deviceNames.contains(text) else { return nil }
        
        self.text = text
    }
    
    // MARK: - Public
    // MARK: - Private
}
