//
//  JSONEntryList.swift
//  Akasha
//

/// The entries of a list, each beside the strings its place in the list is read from.
struct JSONEntryList {
    // MARK: - Property
    private let writer = JSONWriter(form: .compact)
    private var entries: [(order: [String], value: JSONValue)] = []
    
    /// The entries, those equal to one another once, ordered by their strings in turn, each in ascending code point
    /// order, and where all of these are the same by their text in the compact form.
    var values: [JSONValue] {
        let sorted = entries.sorted { first, second in
            for (string, other) in zip(first.order, second.order) where !string.utf8.elementsEqual(other.utf8) {
                return string.utf8.lexicographicallyPrecedes(other.utf8)
            }
            
            return first.order.count < second.order.count
        }
        
        return sorted.reduce(into: []) { values, entry in
            if values.last != entry.value {
                values.append(entry.value)
            }
        }
    }
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// Adds an entry ordered by `strings`, which equal entries share.
    mutating func append(_ value: JSONValue, orderedBy strings: [String] = []) {
        entries.append((order: strings + [writer.write(value)], value: value))
    }
    
    // MARK: - Private
}
