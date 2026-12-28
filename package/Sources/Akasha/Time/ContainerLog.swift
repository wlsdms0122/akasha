//
//  ContainerLog.swift
//  Akasha
//

/// The places that each `located` read asks something to be in, with the time it asks at and the branch it is read in.
/// Its reading reads where the entity is and not where the place is, which the grounds of a truth tell as well. A
/// class, as every reading adds to one log; a search drops those it adds (`scoped(_:)`).
final class ContainerLog {
    // MARK: - Property
    typealias Container = (branch: String?, place: String, moment: Moment)
    
    /// Those read, each once, in the order first read.
    private(set) var read: [Container] = []
    /// Those read while noting, each once, in the order first read; `nil` while not.
    private var noted: [Container]?
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    func add(_ place: String, at moment: Moment, in branch: String?) {
        let container = (branch: branch, place: place, moment: moment)
        if !read.contains(where: { $0 == container }) {
            read.append(container)
        }
        if noted?.contains(where: { $0 == container }) == false {
            noted?.append(container)
        }
    }
    
    /// What `read` gives, and the places read while it reads, those read before too.
    func noting<Result>(_ read: () -> Result) -> (result: Result, read: [Container]) {
        let outer = noted
        noted = []
        let result = read()
        let inner = noted ?? []
        noted = outer
        inner.forEach { add($0.place, at: $0.moment, in: $0.branch) }
        
        return (result: result, read: inner)
    }
    
    /// What `read` gives, the places it adds added for it alone.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        let outer = self.read
        defer { self.read = outer }
        
        return try read()
    }
    
    // MARK: - Private
}
