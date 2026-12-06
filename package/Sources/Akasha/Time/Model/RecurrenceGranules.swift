//
//  RecurrenceGranules.swift
//  Akasha
//

/// The granules a recurrence's occurrence windows are read from: those the forms of `first` name of the span's unit or
/// a unit after it, or else the granule of the span's unit holding the first point. Occurrence k's window from one lies
/// in the granules from the one `least`, each number times k, places after it to the one `most` so places. Where both
/// spans repeat one length on, the windows are read by residue; where not, they widen or narrow and are listed.
struct RecurrenceGranules {
    // MARK: - Property
    let granules: [FormGranule]
    /// Whether occurrence 0's window is its own, the first point's: where a form of `first` names no granule.
    let hasFirstWindow: Bool
    /// How many windows one occurrence's constraint lists: one for each residue or each window listed, one for the
    /// rays, and occurrence 0's own.
    let windowCount: Int
    /// `nil` where the windows are listed, or where `windowCount` is past `occurrence_windows` or past `Int`'s range.
    let periodicity: Periodicity?
    /// By residue below `periodicity.count`, or by window listed in the order of the occurrences, the start of the
    /// granule `least` places from each of `granules`, in their order.
    let starts: [[Int]]
    /// As `starts`, of the granule `most` places: `starts` itself where `every` is one span.
    let ends: [[Int]]
    /// For each of `granules`, the start from which the windows of every occurrence not listed lie, together all of
    /// that granule's unit from there on where they widen, and bounded by it from outside past `occurrence_windows`;
    /// empty where every window is listed or read by residue.
    let rays: [Int]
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
        ends: [[Int]],
        rays: [Int],
        definitions: [TimeAtom]
    ) {
        self.granules = granules
        self.hasFirstWindow = hasFirstWindow
        self.windowCount = windowCount
        self.periodicity = periodicity
        self.starts = starts
        self.ends = ends
        self.rays = rays
        self.definitions = definitions
        self.conditions = granules.flatMap(\.conditions)
    }
    
    // MARK: - Public
    // MARK: - Private
}
