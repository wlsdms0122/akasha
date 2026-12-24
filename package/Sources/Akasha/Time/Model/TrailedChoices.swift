//
//  TrailedChoices.swift
//  Akasha
//

/// The open choices of one search of `ComponentNetwork`, changed in place, each change recorded on a trail that
/// `undo(to:)` takes back to a mark. Each choice sits at a slot and the choices run from the last slot down, so those
/// added last come first. Each holds its number in the search's `ChoiceAgenda`, `nil` while it is new, the branches
/// that added it or ruled out a child it was added with, and the choice the search began with that it comes from,
/// whose weight counts the conflicts it took part in, whatever is undone.
struct TrailedChoices {
    // MARK: - Property
    private typealias Entry = (choice: SearchChoice, number: Int?, levels: DecisionLevels, origin: Int, isHeld: Bool)
    
    /// The fewest children a choice is held with once checked.
    private static let fewest = 2
    
    /// At each slot, its choice, its number in the agenda, the branches it was derived from, the choice begun with that
    /// it comes from, and whether it is held rather than removed.
    private var slots: [Entry]
    /// Each slot changed and what it held before, oldest first.
    private var trail: [(slot: Int, entry: Entry)] = []
    /// At each number of the agenda, the slot last numbered by it.
    private var slotsByNumber: [Int] = []
    /// By each choice begun with, one more than the conflicts it, or a choice it opened, took part in.
    private var weights: [Int]
    /// Whether a weight counts any conflict.
    private var isWeighted = false
    /// Whether conflicts are counted; where they are not, the choice with the fewest children comes next.
    private let isWeighing: Bool
    /// The slots held without a number, added or branched since the last check started.
    private var unnumbered: [Int]
    /// How many changes the network had recorded where the numbered choices were last checked; `nil` where none is.
    private(set) var checked: Int?
    
    /// The point `undo(to:)` returns to.
    var mark: (trail: Int, slots: Int, checked: Int?) {
        (trail: trail.count, slots: slots.count, checked: checked)
    }
    
    /// The choices held, in order, each with its number in the agenda.
    var entries: [(choice: SearchChoice, number: Int?)] {
        slots.indices.reversed().compactMap { slot in
            slots[slot].isHeld ? (choice: slots[slot].choice, number: slots[slot].number) : nil
        }
    }
    
    // MARK: - Initializer
    /// The choices, each new.
    init(new choices: [SearchChoice], isWeighing: Bool = false) {
        self.isWeighing = isWeighing
        self.slots = choices.reversed().enumerated().map { origin, choice in
            (choice: choice, number: nil, levels: .none, origin: origin, isHeld: true)
        }
        self.weights = Array(repeating: 1, count: choices.count)
        self.unnumbered = Array(choices.indices.reversed())
        self.checked = nil
    }
    
    // MARK: - Public
    /// Starts a check where the network had recorded `checked` changes: the slots due, in order, are those held without
    /// a number and those numbered by `numbers`, or every one held where `numbers` is `nil`.
    mutating func startCheck(changed numbers: [Int]?, checked: Int) -> [Int] {
        var due = unnumbered
        unnumbered = []
        self.checked = checked
        guard let numbers else { return slots.indices.reversed().filter { slots[$0].isHeld } }
        
        for number in numbers {
            let slot = slotsByNumber[number]
            if slots[slot].isHeld, slots[slot].number == number {
                due.append(slot)
            }
        }
        due.sort(by: >)
        
        return due
    }
    
    /// The choice at the slot.
    func choice(at slot: Int) -> SearchChoice {
        slots[slot].choice
    }
    
    /// The branches the choice at the slot was derived from: what added it and what ruled out its other children.
    func levels(at slot: Int) -> DecisionLevels {
        slots[slot].levels
    }
    
    /// The number in the agenda of the choice at the slot, `nil` while it is new.
    func number(at slot: Int) -> Int? {
        slots[slot].number
    }
    
    /// The choice begun with that the choice at the slot comes from.
    func origin(at slot: Int) -> Int {
        slots[slot].origin
    }
    
    /// Counts a conflict that the choice begun with, or a choice it opened, took part in.
    mutating func weigh(_ origin: Int) {
        guard isWeighing else { return }
        
        weights[origin] += 1
        isWeighted = true
    }
    
    /// The slot of the first choice with the greatest weight for each of its children, the fewest children while none
    /// is weighed, definitions left out without `allowsDefinitions`; `nil` where none is. Every choice held once
    /// checked has two children or more, so while none is weighed the first with two ends the walk.
    func next(allowsDefinitions: Bool) -> Int? {
        var next: (slot: Int, weight: Int, width: Int)?
        for slot in slots.indices.reversed() where slots[slot].isHeld {
            let choice = slots[slot].choice
            let width = choice.disjuncts.count
            let weight = weights[slots[slot].origin]
            guard
                next.map({ $0.weight * width < weight * $0.width }) ?? true,
                allowsDefinitions || !choice.isDefinition
            else {
                continue
            }
            
            next = (slot: slot, weight: weight, width: width)
            guard isWeighted || width > Self.fewest else { break }
        }
        
        return next?.slot
    }
    
    /// Adds the choices first, in order, each new, opened by a choice that comes from `origin` and derived from the
    /// branches at `levels`.
    mutating func add(_ choices: [SearchChoice], from origin: Int, derivedFrom levels: DecisionLevels = .none) {
        for choice in choices.reversed() {
            unnumbered.append(slots.count)
            slots.append((choice: choice, number: nil, levels: levels, origin: origin, isHeld: true))
        }
    }
    
    /// Holds the choice at the slot as `choice`, which keeps some of its children, under `number`; the branches at
    /// `levels` ruled out the others.
    mutating func keep(
        _ choice: SearchChoice,
        number: Int,
        at slot: Int,
        derivedFrom levels: DecisionLevels = .none
    ) {
        let entry = slots[slot]
        guard entry.number != number || entry.choice.disjuncts.count != choice.disjuncts.count else { return }
        
        trail.append((slot: slot, entry: entry))
        slots[slot].choice = choice
        slots[slot].number = number
        slots[slot].levels.formUnion(levels)
        if number == slotsByNumber.count {
            slotsByNumber.append(slot)
        } else {
            slotsByNumber[number] = slot
        }
    }
    
    /// Removes the choice at the slot.
    mutating func remove(at slot: Int) {
        trail.append((slot: slot, entry: slots[slot]))
        slots[slot].isHeld = false
    }
    
    /// Makes the choice at `position` in order, or each where it is `nil`, an ordinary choice, as new.
    mutating func branch(at position: Int?) {
        let held = slots.indices.reversed().filter { slots[$0].isHeld }
        for slot in position.map({ [held[$0]] }) ?? held {
            trail.append((slot: slot, entry: slots[slot]))
            slots[slot].choice = slots[slot].choice.branched()
            slots[slot].number = nil
            unnumbered.append(slot)
        }
        unnumbered.sort(by: >)
    }
    
    /// Takes back every change made since `mark`. A mark is taken with every choice held numbered.
    mutating func undo(to mark: (trail: Int, slots: Int, checked: Int?)) {
        while trail.count > mark.trail {
            let change = trail.removeLast()
            slots[change.slot] = change.entry
        }
        slots.removeLast(slots.count - mark.slots)
        unnumbered = []
        checked = mark.checked
    }
    
    // MARK: - Private
}
