//
//  CalendarFrame.swift
//  Akasha
//

/// A calendar on world time: its granules, and the node of its start, from which they are counted. The reference
/// calendar starts at node 0.
struct CalendarFrame {
    // MARK: - Property
    let grid: CalendarGrid
    let origin: Int
    /// The calendar whose start its start lies a fixed distance past in every placement, and that distance: the root
    /// of the calendar it starts at a date of, past which it lies as far as that root's distance plus where the date
    /// starts, or itself at 0 where its start is no date.
    let root: (calendar: String, offset: BigInteger)
    
    // MARK: - Initializer
    init(grid: CalendarGrid, origin: Int, root: (calendar: String, offset: BigInteger)) {
        self.grid = grid
        self.origin = origin
        self.root = root
    }
    
    // MARK: - Public
    // MARK: - Private
}
