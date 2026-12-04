//
//  TimeAtom.swift
//  Akasha
//

// One condition a placement of the points meets. Points and the instants a record's forms lean on are nodes, by
// index; node 0 is instant 0 of the reference calendar.
enum TimeAtom {
    // MARK: - Property
    // `to` lies after `from` by at most `most`.
    case difference(from: Int, to: Int, most: Bound)
    // `node` lies on a start of `granularity`, counted from `origin`, its calendar's start.
    case alignment(node: Int, origin: Int, Granularity)
    // `to` lies where `step` maps `from`, both counted from `origin`.
    case step(from: Int, to: Int, origin: Int, GranuleStep)
    // A number past `Int`'s range: no placement meets it.
    case never
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
