//
//  LivedStretchInterior.swift
//  Akasha
//

/// The personal times read inside lived stretches: each point read there, and each split of the course, one entry for
/// each stretch of a reading, so every reader there reads one course. A class, as every reader of one world adds to
/// one table.
final class LivedStretchInterior {
    // MARK: - Property
    /// An entry at `node`: a point, whose personal time is read from `before`, equal to `after`; or a split, the
    /// course before it at most the personal time read from `before` and from it on at least that read from `after`.
    typealias Entry = (node: Int, before: Int, after: Int)
    
    private let table: PointTable
    /// By the origin before a stretch in a reading, which names the two, each entry read inside it, in the order they
    /// were first read.
    private var entries: [Int: [Entry]] = [:]
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    /// The origin of `node` inside the stretch, and the entries first read inside it before `node`.
    func origin(of node: Int, inside stretch: LivedStretchOrigins) -> (origin: Int, earlier: [Entry]) {
        let read = entries[stretch.before] ?? []
        if let index = read.firstIndex(where: { $0.node == node && $0.before == $0.after }) {
            return (origin: read[index].before, earlier: Array(read[..<index]))
        }
        
        let origin = table.makeNode()
        entries[stretch.before, default: []].append((node: node, before: origin, after: origin))
        
        return (origin: origin, earlier: read)
    }
    
    /// A new split of the course inside the stretch, at a node of its own, and the entries read inside it before.
    func split(inside stretch: LivedStretchOrigins) -> (split: Entry, earlier: [Entry]) {
        let read = entries[stretch.before] ?? []
        let split = (node: table.makeNode(), before: table.makeNode(), after: table.makeNode())
        entries[stretch.before, default: []].append(split)
        
        return (split: split, earlier: read)
    }
    
    /// The origin of `node` inside the stretch where a reader has read it there; `nil` where none has.
    func read(_ node: Int, inside stretch: LivedStretchOrigins) -> Int? {
        entries[stretch.before]?.first { $0.node == node && $0.before == $0.after }?.before
    }
    
    // MARK: - Private
}
