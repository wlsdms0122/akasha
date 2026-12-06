//
//  ConfigReader.swift
//  Akasha
//

import Foundation

/// Reads the user's config file (AKASHA-10, Resource limits), written in a subset of TOML: blank lines, `#` comments
/// on a line of their own or after a value, `[table]` headers, and `key = <integer>` with TOML's decimal integer
/// syntax without a sign. Only the table `[limits]` is known, and in it only the names of the resource limits, each a
/// positive integer of at most 2^53 - 1 set at most once.
struct ConfigReader {
    // MARK: - Property
    /// The config file's path.
    let path: String
    
    private static let table = "limits"
    private static let form = "not a blank line, a comment, [table] or key = <integer>"
    
    // MARK: - Initializer
    /// The reader of the file at `path`.
    init(path: String) {
        self.path = path
    }
    
    /// The reader of the config file `environment` places: `akasha/config.toml` in `XDG_CONFIG_HOME` where that is an
    /// absolute path, and otherwise in `.config` in `HOME` where that is; `nil` where neither is.
    init?(environment: [String: String]) {
        if let folder = environment["XDG_CONFIG_HOME"], folder.hasPrefix("/") {
            self.init(path: Self.joined(folder, "akasha/config.toml"))
        } else if let home = environment["HOME"], home.hasPrefix("/") {
            self.init(path: Self.joined(home, ".config/akasha/config.toml"))
        } else {
            return nil
        }
    }
    
    // MARK: - Public
    /// The limits the file sets; none where there is no file.
    func limits() throws(ConfigFault) -> [ResourceLimit: Int] {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) else { return [:] }
        guard
            !isFolder.boolValue,
            let data = FileManager.default.contents(atPath: path),
            let text = String(data: data, encoding: .utf8)
        else {
            throw ConfigFault(path: path, line: nil, problem: "cannot be read as UTF-8 text")
        }
        
        return try limits(in: text)
    }
    
    /// The limits `text`, the file's content, sets.
    func limits(in text: String) throws(ConfigFault) -> [ResourceLimit: Int] {
        var limits: [ResourceLimit: Int] = [:]
        var tables: Set<String> = []
        var current: String?
        // A line ends at LF or CRLF, which Swift reads as one character.
        let lines = text.split(omittingEmptySubsequences: false) { $0 == "\n" || $0 == "\r\n" }
        for (index, line) in lines.enumerated() {
            let fault = { (problem: String) in ConfigFault(path: self.path, line: index + 1, problem: problem) }
            let content = trimmed(line.prefix { $0 != "#" })
            guard !content.isEmpty else { continue }
            
            if content.hasPrefix("[") && content.hasSuffix("]") {
                let name = trimmed(content.dropFirst().dropLast())
                guard isBareKey(name) else { throw fault(Self.form) }
                guard name == Self.table else { throw fault("unknown table [\(name)]") }
                guard tables.insert(String(name)).inserted else { throw fault("table [\(name)] given twice") }
                
                current = String(name)
                continue
            }
            
            let sides = content.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard sides.count == 2 else { throw fault(Self.form) }
            
            let key = trimmed(sides[0])
            let value = trimmed(sides[1])
            guard isBareKey(key), !value.isEmpty else { throw fault(Self.form) }
            guard current == Self.table, let limit = ResourceLimit(rawValue: String(key)) else {
                throw fault("unknown key \(key)" + (current.map { " in [\($0)]" } ?? " outside [\(Self.table)]"))
            }
            guard limits[limit] == nil else { throw fault("key \(key) given twice") }
            guard let number = integer(value) else {
                throw fault("\(key) is not a positive integer of at most \(ResourceLimit.largest)")
            }
            
            limits[limit] = number
        }
        
        return limits
    }
    
    // MARK: - Private
    private static func joined(_ folder: String, _ rest: String) -> String {
        (folder.hasSuffix("/") ? folder : folder + "/") + rest
    }
    
    /// `text` without the spaces and tabs around it.
    private func trimmed(_ text: Substring) -> Substring {
        let isBlank: (Character) -> Bool = { $0 == " " || $0 == "\t" }
        let start = text.firstIndex { !isBlank($0) } ?? text.endIndex
        let end = text.lastIndex { !isBlank($0) }.map { text.index(after: $0) } ?? start
        
        return text[start..<end]
    }
    
    /// Whether `text` is a TOML bare key: ASCII letters, digits, `_` and `-`, at least one.
    private func isBareKey(_ text: Substring) -> Bool {
        !text.isEmpty && text.unicodeScalars.allSatisfy { scalar in
            ("a"..."z").contains(scalar) || ("A"..."Z").contains(scalar) || ("0"..."9").contains(scalar)
                || scalar == "_" || scalar == "-"
        }
    }
    
    /// The value of `text`, a TOML decimal integer without a sign, `_` only between two digits, where it is positive
    /// and at most `ResourceLimit.largest`; `nil` otherwise.
    private func integer(_ text: Substring) -> Int? {
        let parts = text.split(separator: "_", omittingEmptySubsequences: false)
        guard parts.allSatisfy({ !$0.isEmpty }) else { return nil }
        
        return ResourceLimit.value(of: Substring(parts.joined()))
    }
}
