//
//  TrailedChoices.swift
//  Akasha
//

/// The open choices of one search of `ComponentNetwork`, changed in place, each change recorded on a trail that
/// `undo(to:)` takes back to a mark. Each choice sits at a slot and the choices run from the last slot down, so those
/// added last come first. Each holds its number in the search's `ChoiceAgenda`, `nil` while it is new.
struct TrailedChoices {
    // MARK: - Property
    /// The fewest children a choice is held with once checked.
    private static let fewest = 2
    
    /// At each slot, its choice, its number in the agenda, and whether it is held rather than removed.
    private var slots: [(choice: SearchChoice, number: Int?, isHeld: Bool)]
    /// Each slot changed and what it held before, oldest first.
    private var trail: [(slot: Int, entry: (choice: SearchChoice, number: Int?, isHeld: Bool))] = []
    /// At each number of the agenda, the slot last numbered by it.
    private var slotsByNumber: [Int] = []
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
    init(new choices: [SearchChoice]) {
        self.slots = choices.reversed().map { (choice: $0, number: nil, isHeld: true) }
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
    
    /// The number in the agenda of the choice at the slot, `nil` while it is new.
    func number(at slot: Int) -> Int? {
        slots[slot].number
    }
    
    /// The slot of the first choice with the fewest children, definitions left out without `allowsDefinitions`; `nil`
    /// where none is. Every choice held once checked has two children or more, so the first with two ends the walk.
    func firstFewest(allowsDefinitions: Bool) -> Int? {
        var first: (slot: Int, width: Int)?
        for slot in slots.indices.reversed() where slots[slot].isHeld {
            let width = slots[slot].choice.disjuncts.count
            guard width < first?.width ?? .max, allowsDefinitions || !slots[slot].choice.isDefinition else { continue }
            
            first = (slot: slot, width: width)
            guard width > Self.fewest else { break }
        }
        
        return first?.slot
    }
    
    /// Adds the choices first, in order, each new.
    mutating func add(_ choices: [SearchChoice]) {
        for choice in choices.reversed() {
            unnumbered.append(slots.count)
            slots.append((choice: choice, number: nil, isHeld: true))
        }
    }
    
    /// Holds the choice at the slot as `choice`, which keeps some of its children, under `number`.
    mutating func keep(_ choice: SearchChoice, number: Int, at slot: Int) {
        let entry = slots[slot]
        guard entry.number != number || entry.choice.disjuncts.count != choice.disjuncts.count else { return }
        
        trail.append((slot: slot, entry: entry))
        slots[slot] = (choice: choice, number: number, isHeld: true)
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
            slots[slot] = (choice: slots[slot].choice.branched(), number: nil, isHeld: true)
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
