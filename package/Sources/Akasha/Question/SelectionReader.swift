//
//  SelectionReader.swift
//  Akasha
//

/// Applies a list question's `select` to its entries: an entry is kept where `type`, where given, is its kind, and the
/// event selector picks one of the events it rests on in some history. Where the selector reads histories, each entry
/// kept holds `picked`, the truth of its being picked.
struct SelectionReader {
    // MARK: - Property
    private let selection: Selection?
    private let picks: PickReader?
    
    /// Whether its pick of an entry may differ between histories.
    var readsHistories: Bool {
        selection?.readsHistories ?? false
    }
    
    // MARK: - Initializer
    /// Without a selection every entry is kept.
    init(_ selection: Selection?, world: WorldHistory) {
        self.selection = selection
        self.picks = selection?.events.map { selector in
            PickReader(selector: selector, world: world, containment: PlaceContainment(canon: world.canon))
        }
    }
    
    // MARK: - Public
    /// The truth across the histories of `branch` that the entry of kind `kind` resting on `events` is picked: `false`
    /// where it is not kept.
    func truth(of kind: String?, resting events: [String], in branch: String?) -> Truth {
        if let type = selection?.type, type != kind {
            return .false
        }
        
        return picks?.truth(of: events, in: branch) ?? .true
    }
    
    /// The entry's members as the answer holds them: with `picked` beside them where the selector reads histories.
    func entry(_ members: [JSONMember], picked: Truth) -> JSONValue {
        guard readsHistories else { return .object(JSONObject(distinct: members)) }
        
        return .object(JSONObject(distinct: members + [JSONMember(name: "picked", value: .string(picked.rawValue))]))
    }
    
    // MARK: - Private
}
