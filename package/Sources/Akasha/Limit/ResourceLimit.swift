//
//  ResourceLimit.swift
//  Akasha
//

/// One bound the implementation puts on its work, named by what it counts. Each is set on its own, and none moves with
/// another.
enum ResourceLimit: String, CaseIterable, Comparable, Sendable {
    // MARK: - Property
    /// Branches one search for a history visits before it stops.
    case visits
    /// Solutions one search collects before it stops, and the solutions stand for no more.
    case solutions
    /// Choices of a stage for each stop past which an entity's lines of stages are not read.
    case stageChoices = "stage_choices"
    /// Searches with a point held within an interval that one `fit` makes under the records, and under each pair of
    /// stays.
    case fitSearches = "fit_searches"
    /// Routes with `period` serving one pair past which its travel time is not read.
    case periodicRoutes = "periodic_routes"
    /// Rounds of tightening before a network is taken as settled.
    case tighteningRounds = "tightening_rounds"
    /// Granule starts across which a step's bound is carried before it is carried to the last one reached.
    case granuleSteps = "granule_steps"
    /// Windows one occurrence's constraint lists, past which those it leaves out give way to the instants at or after
    /// the earliest of their starts.
    case occurrenceWindows = "occurrence_windows"
    /// Windows of the unions of one time's forms listed over their common period, past which two or more of them are
    /// not read together.
    case periodWindows = "period_windows"
    /// Branches one network's linear relaxation is split into on granule starts before its placements on them are
    /// left undecided.
    case relaxationBranches = "relaxation_branches"
    
    /// The largest value a limit takes, the largest integer a JSON number holds exactly.
    static let largest = 9_007_199_254_740_991
    
    /// The name a command line, the config file and `limits_reached` give it.
    var name: String {
        rawValue
    }
    
    /// Its value where neither the config file nor the command line sets it.
    var defaultValue: Int {
        switch self {
        case .visits:
            return 200_000
            
        case .solutions, .fitSearches:
            return 64
            
        case .stageChoices:
            return 256
            
        case .periodicRoutes:
            return 6
            
        case .tighteningRounds:
            return 2_000
            
        case .granuleSteps, .relaxationBranches, .periodWindows:
            return 4_096
            
        case .occurrenceWindows:
            return 64
        }
    }
    
    /// What it counts, as `help` writes it.
    var summary: String {
        switch self {
        case .visits:
            return "branches one search for a history visits"
            
        case .solutions:
            return "solutions one search collects to read ranges from"
            
        case .stageChoices:
            return "combinations of an entity's stage choices compared"
            
        case .fitSearches:
            return "searches one fit makes for where a point may lie under one check"
            
        case .periodicRoutes:
            return "routes with a period serving one pair of places read"
            
        case .tighteningRounds:
            return "rounds of tightening one network"
            
        case .granuleSteps:
            return "granule starts one step's bound is carried across"
            
        case .occurrenceWindows:
            return "windows one occurrence of a recurrence is held to"
            
        case .periodWindows:
            return "windows the forms of one time are listed over in their common period"
            
        case .relaxationBranches:
            return "branches one network's linear relaxation is split into on granule starts"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    static func < (left: ResourceLimit, right: ResourceLimit) -> Bool {
        left.name < right.name
    }
    
    /// The value `text` writes: a positive integer of at most `largest` in decimal digits without a leading zero;
    /// `nil` where it is of no such form.
    static func value(of text: Substring) -> Int? {
        guard
            let first = text.utf8.first,
            first != UInt8(ascii: "0"),
            text.utf8.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }),
            let value = Int(text),
            value <= largest
        else {
            return nil
        }
        
        return value
    }
    
    // MARK: - Private
}
