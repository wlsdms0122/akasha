//
//  CheckedChoices.swift
//  Akasha
//

/// The choices a visit of `ComponentNetwork`'s search holds, in order, each with its number in the search's
/// `ChoiceAgenda`, `nil` while it is new, and how many changes the network had recorded where those numbered were last
/// checked, each kept as it is. The network is never undone past that point while they are held.
struct CheckedChoices {
    // MARK: - Property
    /// The choices, in order, each with its number in the agenda, `nil` while it is new.
    private(set) var entries: [(choice: SearchChoice, number: Int?)]
    /// How many changes the network had recorded where the numbered choices were last checked; `nil` where none is.
    let checked: Int?
    
    /// The choices, in order.
    var choices: [SearchChoice] {
        entries.map(\.choice)
    }
    
    // MARK: - Initializer
    /// The choices, each new.
    init(new choices: [SearchChoice]) {
        self.entries = choices.map { (choice: $0, number: nil) }
        self.checked = nil
    }
    
    /// No choice yet, those numbered to be checked where the network had recorded `checked` changes.
    init(checked: Int) {
        self.entries = []
        self.checked = checked
    }
    
    private init(entries: [(choice: SearchChoice, number: Int?)], checked: Int?) {
        self.entries = entries
        self.checked = checked
    }
    
    // MARK: - Public
    // Adds the choice last, under its number in the agenda, `nil` where it is new.
    mutating func append(_ choice: SearchChoice, number: Int?) {
        entries.append((choice: choice, number: number))
    }
    
    /// The same choices after the new ones.
    func following(_ new: [SearchChoice]) -> CheckedChoices {
        guard !new.isEmpty else { return self }
        
        return CheckedChoices(entries: new.map { (choice: $0, number: nil) } + entries, checked: checked)
    }
    
    /// The same choices without the one at `index`.
    func removing(at index: Int) -> CheckedChoices {
        var entries = entries
        entries.remove(at: index)
        
        return CheckedChoices(entries: entries, checked: checked)
    }
    
    /// The same choices with the one at `index`, or each where it is `nil`, made an ordinary choice, as new.
    func branching(at index: Int?) -> CheckedChoices {
        let entries = entries.indices.map { position in
            index == nil || position == index
                ? (choice: entries[position].choice.branched(), number: nil)
                : entries[position]
        }
        
        return CheckedChoices(entries: entries, checked: checked)
    }
    
    // MARK: - Private
}
