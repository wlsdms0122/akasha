//
//  RecurrenceGranules.swift
//  Akasha
//

/// The granules a recurrence's occurrence windows are read from: those the forms of `first` name of the span's unit or
/// a unit after it, or else the granule of the span's unit holding the first point. Occurrence k's window from one of
/// them lies in the granule the span, each number times k, places after it. Taken `periodicity.count` times more, the
/// span places it `periodicity.length` later, so the windows are read from the granules placed for each residue
/// below `count`, each repeated a whole number of lengths on.
struct RecurrenceGranules {
    // MARK: - Property
    let granules: [FormGranule]
    /// Whether occurrence 0's window is its own, the first point's: where a form of `first` names no granule.
    let hasFirstWindow: Bool
    /// How many windows one occurrence's constraint lists: one for each residue, and occurrence 0's own.
    let windowCount: Int
    /// `nil` where `windowCount` is past `occurrence_windows` or past `Int`'s range.
    let periodicity: Periodicity?
    /// By residue below `periodicity.count`, the start of the granule placed from each of `granules`, in their order.
    let starts: [[Int]]
    /// Place the granules and their starts; they hold in every placement.
    let definitions: [TimeAtom]
    /// Hold a granule to the granules a range places, one of which it is; they hold where a window is read from it.
    let conditions: [TimeAtom]
    
    // MARK: - Initializer
    init(
        granules: [FormGranule],
        hasFirstWindow: Bool,
        windowCount: Int,
        periodicity: Periodicity?,
        starts: [[Int]],
        definitions: [TimeAtom]
    ) {
        self.granules = granules
        self.hasFirstWindow = hasFirstWindow
        self.windowCount = windowCount
        self.periodicity = periodicity
        self.starts = starts
        self.definitions = definitions
        self.conditions = granules.flatMap(\.conditions)
    }
    
    // MARK: - Public
    // MARK: - Private
}
