//
//  PersonalPointPlacer.swift
//  Akasha
//

/// Places points of personal time in the world time of one stage, whose personal time runs with it from `origin`: a
/// node for each, at the instant the stage would reach it, defined once however often it is read. A point of several
/// readings, or of one that may not be read, has a truth node of whether it is read as well. A class, as the
/// definitions gather while the points are read.
final class PersonalPointPlacer {
    // MARK: - Property
    private let origin: Int
    private let reader: TimeFormReader
    private let table: PointTable
    private var places: [[PersonalPoint]: (node: Int, isRead: Int?)] = [:]
    /// The constraints that place the nodes, each of which holds in every placement.
    private(set) var definitions: [TimeConstraint] = []
    
    // MARK: - Initializer
    init(origin: Int, reader: TimeFormReader, table: PointTable) {
        self.origin = origin
        self.reader = reader
        self.table = table
    }
    
    // MARK: - Public
    /// The node of the point, `nil` where it lies before every instant, and the truth node of whether it is read,
    /// `nil` where it always is; `nil` for a point without readings, which is read in no history.
    func placed(_ point: PersonalStretch.Point) -> PersonalStretch.Place? {
        guard !point.readings.isEmpty else { return nil }
        
        let readings = point.readings.compactMap { $0 }
        guard readings.count == point.readings.count else { return (node: nil, isRead: nil) }
        
        if let place = places[readings] {
            return (node: place.node, isRead: place.isRead)
        }
        let place = place(readings, absent: point.absent)
        places[readings] = place
        
        return (node: place.node, isRead: place.isRead)
    }
    
    // MARK: - Private
    private func place(_ readings: [PersonalPoint], absent: TimeConstraint) -> (node: Int, isRead: Int?) {
        if readings.count == 1, readings[0].condition.isAlways {
            let read = reader.node(at: readings[0], from: origin)
            definitions += read.definition.isAlways ? [] : [read.definition]
            
            return (node: read.node, isRead: nil)
        }
        
        let node = table.makeNode()
        let isRead = table.makeNode()
        let cases = readings.map { reading in
            TimeFormula.all([
                ChoiceTable.truth(of: isRead, isNegated: false).formula,
                reading.condition
            ] + reader.placing(node, at: reading, from: origin).map { .atom($0) })
        }
        let unread = ChoiceTable.truth(of: isRead, isNegated: true).and(absent)
        definitions.append(TimeConstraint(formula: .any(cases + [unread.formula])))
        
        return (node: node, isRead: isRead)
    }
}
