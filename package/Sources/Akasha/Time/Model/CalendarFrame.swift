//
//  CalendarFrame.swift
//  Akasha
//

/// A calendar on world time: its granules, and the node of its start, from which they are counted (AKASHA-3, Other
/// calendars). The reference calendar starts at node 0.
struct CalendarFrame {
    // MARK: - Property
    let grid: CalendarGrid
    let origin: Int
    
    // MARK: - Initializer
    init(grid: CalendarGrid, origin: Int) {
        self.grid = grid
        self.origin = origin
    }
    
    // MARK: - Public
    // MARK: - Private
}
