//
//  FormGranule.swift
//  Akasha
//

/// The granule a time form names, as the node of its start: the granule of an `at` form's full date or the one an
/// offset form's span places, any of those a range places where it is one of them, or the granule of a unit holding
/// a point, which no form names and which has no part list. With it go its calendar, its unit and the part list whose
/// window in it the form takes. `definitions` place its start and hold in every placement; `conditions` hold its
/// start to the granules a range places.
struct FormGranule {
    // MARK: - Property
    let start: Int
    let calendar: String
    let frame: CalendarFrame
    let unit: GridUnit
    let part: PartList?
    let definitions: [TimeAtom]
    let conditions: [TimeAtom]
    
    var granularity: Granularity {
        Granularity(grid: frame.grid, unit: unit)
    }
    
    // MARK: - Initializer
    init(
        start: Int,
        calendar: String,
        frame: CalendarFrame,
        unit: GridUnit,
        part: PartList?,
        definitions: [TimeAtom],
        conditions: [TimeAtom] = []
    ) {
        self.start = start
        self.calendar = calendar
        self.frame = frame
        self.unit = unit
        self.part = part
        self.definitions = definitions
        self.conditions = conditions
    }
    
    // MARK: - Public
    // MARK: - Private
}
