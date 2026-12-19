//
//  LivedStretchInterior.swift
//  Akasha
//

/// The personal times read inside lived stretches: each point read there, and each split of the course, one entry for
/// each stretch of a reading, so every reader there reads one course. A class, as every reader of one world adds to
/// one table.
final class LivedStretchInterior {
    // MARK: - Property
    private let table: PointTable
    /// By the origin before a stretch in a reading, which names the two, each entry read inside it, in the order they
    /// were first read.
    private var entries: [Int: [CourseEntry]] = [:]
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    /// The origin of `node` inside the stretch, and the entries first read inside it before `node`.
    func origin(of node: Int, inside stretch: LivedStretchOrigins) -> (origin: Int, earlier: [CourseEntry]) {
        let read = entries[stretch.before] ?? []
        for (index, entry) in read.enumerated() {
            guard let origin = Self.origin(of: node, in: entry) else { continue }
            
            return (origin: origin, earlier: Array(read[..<index]))
        }
        
        let origin = table.makeNode()
        entries[stretch.before, default: []].append(.point(node: node, origin: origin))
        
        return (origin: origin, earlier: read)
    }
    
    /// A new split of the course inside the stretch, at nodes of its own, one for its start and its end where it is not
    /// `isGapped`, and the entries read inside it before.
    func split(inside stretch: LivedStretchOrigins, isGapped: Bool) -> (split: CourseEntry, earlier: [CourseEntry]) {
        let read = entries[stretch.before] ?? []
        let start = table.makeNode()
        let split = CourseEntry.split(
            start: start,
            end: isGapped ? table.makeNode() : start,
            before: table.makeNode(),
            after: table.makeNode()
        )
        entries[stretch.before, default: []].append(split)
        
        return (split: split, earlier: read)
    }
    
    /// The origin of `node` inside the stretch where a reader has read it there, and the entries read inside it before;
    /// else a new origin, which no entry holds, and every entry read inside it. Nothing is entered.
    func read(_ node: Int, inside stretch: LivedStretchOrigins) -> (origin: Int, earlier: [CourseEntry]) {
        let read = entries[stretch.before] ?? []
        for (index, entry) in read.enumerated() {
            guard let origin = Self.origin(of: node, in: entry) else { continue }
            
            return (origin: origin, earlier: Array(read[..<index]))
        }
        
        return (origin: table.makeNode(), earlier: read)
    }
    
    /// Each entry read inside the stretch, in the order they were first read.
    func entries(inside stretch: LivedStretchOrigins) -> [CourseEntry] {
        entries[stretch.before] ?? []
    }
    
    /// What `read` gives, the splits it reads made for it alone: a split stands for one reading of the course, while
    /// the personal origin of a point is the history's, the one every reading of the point reads.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        let outer = entries
        defer {
            for (stretch, inside) in entries {
                let kept = outer[stretch] ?? []
                entries[stretch] = kept + inside.dropFirst(kept.count).filter { entry in
                    guard case .point = entry else { return false }
                    
                    return true
                }
            }
        }
        
        return try read()
    }
    
    // MARK: - Private
    /// The origin of `node` where `entry` is the point read at it.
    private static func origin(of node: Int, in entry: CourseEntry) -> Int? {
        guard case let .point(other, origin) = entry, other == node else { return nil }
        
        return origin
    }
}
