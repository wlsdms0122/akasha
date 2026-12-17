//
//  ChoiceAgenda.swift
//  Akasha
//

/// The choices one search of `ComponentNetwork` keeps checked, each by a number, with an index from each cell of the
/// bounds to the choices whose check reads it: a check reads cells alone, so a scan checks again only the choices that
/// read a cell changed since their last check, the agenda of constraints due to be revised once a bound changes.
struct ChoiceAgenda {
    // MARK: - Property
    // Whether every tracked choice counts as reading a changed cell, so that each scan checks every choice.
    @TaskLocal static var checksEveryChoice = false
    
    private let checksEvery: Bool
    /// At each cell's index, the numbers of the choices whose check reads it, oldest first.
    private var readers: [Int: [Int]] = [:]
    /// The cell of each number `readers` gained, in order, so that `undo(to:)` takes the newest back first.
    private var registered: [Int] = []
    /// At each choice's number, the scan that last found a cell it reads changed.
    private var stamps: [Int] = []
    private var scan = 0
    /// The numbers the scan running stamped, in the order stamped.
    private var changedNumbers: [Int] = []
    /// Whether every choice counts as reading a changed cell in the scan now running: the agenda checks every choice,
    /// or the changes since the choices were last checked are not known.
    private var isEveryChanged = false
    
    /// The numbers of the choices that read a cell changed, as the scan running found them; `nil` where every choice
    /// counts as changed.
    var changed: [Int]? {
        isEveryChanged ? nil : changedNumbers
    }
    
    /// The point `undo(to:)` returns to.
    var mark: (tracked: Int, registered: Int) {
        (tracked: stamps.count, registered: registered.count)
    }
    
    // MARK: - Initializer
    init() {
        self.checksEvery = ChoiceAgenda.checksEveryChoice
    }
    
    // MARK: - Public
    /// Starts a scan: notes each choice that reads a cell changed past the first `checked` changes the matrix recorded,
    /// where its tracked choices were last checked; every choice counts as changed where that is `nil` or those changes
    /// are not recorded.
    mutating func startScan(since checked: Int?, in matrix: DistanceMatrix) {
        scan += 1
        changedNumbers.removeAll(keepingCapacity: true)
        guard !checksEvery, let checked, let indices = matrix.changedIndices(since: checked) else {
            isEveryChanged = true
            
            return
        }
        
        isEveryChanged = false
        for index in indices {
            guard let numbers = readers[index] else { continue }
            
            for number in numbers where stamps[number] != scan {
                stamps[number] = scan
                changedNumbers.append(number)
            }
        }
    }
    
    /// Whether the scan running must check the tracked choice again: a cell its check reads changed since its last.
    func isChanged(_ number: Int) -> Bool {
        isEveryChanged || stamps[number] == scan
    }
    
    /// Tracks the choice under a new number, read by each cell its check reads in `ComponentNetwork.propagate`:
    /// whether each child is allowed, and with `isDropped`, whether one is met.
    mutating func track(_ choice: SearchChoice, isDropped: Bool, in matrix: DistanceMatrix) -> Int {
        let number = stamps.count
        stamps.append(0)
        var cells: [Int] = []
        for disjunct in choice.disjuncts {
            Self.appendAllowedReads(of: disjunct, in: matrix, to: &cells)
            if isDropped {
                Self.appendMetReads(of: disjunct, in: matrix, to: &cells)
            }
        }
        cells.sort()
        for (position, cell) in cells.enumerated() where position == 0 || cells[position - 1] != cell {
            readers[cell, default: []].append(number)
            registered.append(cell)
        }
        
        return number
    }
    
    /// Takes back every choice tracked since `mark`.
    mutating func undo(to mark: (tracked: Int, registered: Int)) {
        while registered.count > mark.registered {
            readers[registered.removeLast()]?.removeLast()
        }
        stamps.removeLast(stamps.count - mark.tracked)
    }
    
    // MARK: - Private
    /// The cells `ComponentNetwork.isAllowed(_:in:)` reads for the formula, with `areAllowedInPairs(_:in:)`.
    private static func appendAllowedReads(of formula: TimeFormula, in matrix: DistanceMatrix, to cells: inout [Int]) {
        switch formula {
        case let .atom(atom):
            appendAllowedReads(of: atom, in: matrix, to: &cells)
            
        case let .conjunction(children):
            for (position, child) in children.enumerated() {
                appendAllowedReads(of: child, in: matrix, to: &cells)
                guard case let .atom(.difference(from, to, _)) = child else { continue }
                
                for earlier in children[..<position] {
                    guard case let .atom(.difference(earlierFrom, earlierTo, _)) = earlier else { continue }
                    
                    cells.append(matrix.cellIndex(from: earlierTo, to: from))
                    cells.append(matrix.cellIndex(from: to, to: earlierFrom))
                }
            }
            
        case let .disjunction(children):
            for child in children {
                appendAllowedReads(of: child, in: matrix, to: &cells)
            }
        }
    }
    
    /// The cells `ComponentNetwork.isAllowed(_:in:)` reads for the atom: the bound back over a difference, and both
    /// bounds of each distance a form of a link relates, which its narrowings read and bound.
    private static func appendAllowedReads(of atom: TimeAtom, in matrix: DistanceMatrix, to cells: inout [Int]) {
        switch atom {
        case let .difference(from, to, _):
            cells.append(matrix.cellIndex(from: to, to: from))
            
        case let .link(link):
            for form in [link, link.crossed, link.reversed, link.crossed.reversed] {
                cells.append(matrix.cellIndex(from: form.from, to: form.to))
                cells.append(matrix.cellIndex(from: form.to, to: form.from))
                cells.append(matrix.cellIndex(from: form.baseFrom, to: form.baseTo))
                cells.append(matrix.cellIndex(from: form.baseTo, to: form.baseFrom))
            }
            
        case .alignment, .step, .never, .unknown:
            break
        }
    }
    
    /// The cells `ComponentNetwork.isMet(_:in:)` reads for the formula: the bound over each difference.
    private static func appendMetReads(of formula: TimeFormula, in matrix: DistanceMatrix, to cells: inout [Int]) {
        switch formula {
        case let .atom(.difference(from, to, _)):
            cells.append(matrix.cellIndex(from: from, to: to))
            
        case .atom:
            break
            
        case let .conjunction(children), let .disjunction(children):
            for child in children {
                appendMetReads(of: child, in: matrix, to: &cells)
            }
        }
    }
}
