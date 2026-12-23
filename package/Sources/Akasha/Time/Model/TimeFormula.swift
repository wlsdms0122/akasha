//
//  TimeFormula.swift
//  Akasha
//

/// Atoms joined by conjunction and disjunction as a reading writes them, never multiplied out. An empty conjunction
/// holds in every placement and an empty disjunction in none. Built through `all(_:)` and `any(_:)`, no conjunction
/// holds a conjunction or an empty disjunction, no disjunction holds a disjunction or an empty conjunction, neither
/// holds one child alone, and a step in pieces is the disjunction of its pieces.
enum TimeFormula: Hashable, Sendable {
    // MARK: - Property
    case atom(TimeAtom)
    /// Every child holds.
    case conjunction([TimeFormula])
    /// Some child holds.
    case disjunction([TimeFormula])
    
    /// Holds in every placement.
    static var always: TimeFormula {
        .conjunction([])
    }
    
    /// Holds in no placement.
    static var never: TimeFormula {
        .disjunction([])
    }
    
    var isAlways: Bool {
        guard case let .conjunction(children) = self else { return false }
        
        return children.isEmpty
    }
    
    var isNever: Bool {
        guard case let .disjunction(children) = self else { return false }
        
        return children.isEmpty
    }
    
    /// Its atoms, in the order written.
    var atoms: [TimeAtom] {
        switch self {
        case let .atom(atom):
            return [atom]
            
        case let .conjunction(children), let .disjunction(children):
            return children.flatMap(\.atoms)
        }
    }
    
    /// Whether it holds a disjunction of more than one child: a choice the search makes.
    var hasChoice: Bool {
        switch self {
        case .atom:
            return false
            
        case let .conjunction(children):
            return children.contains(where: \.hasChoice)
            
        case let .disjunction(children):
            return children.count > 1 || children.contains(where: \.hasChoice)
        }
    }
    
    /// Whether every way it holds reads a condition the atoms cannot state, so that no placement is known to meet it.
    var isLoose: Bool {
        switch self {
        case let .atom(atom):
            return atom.isUnknown
            
        case let .conjunction(children):
            return children.contains(where: \.isLoose)
            
        case let .disjunction(children):
            return children.allSatisfy(\.isLoose)
        }
    }
    
    /// The formula with every `.unknown` failing, which holds where it is known to.
    var certain: TimeFormula {
        switch self {
        case let .atom(atom):
            return atom.isUnknown ? .never : self
            
        case let .conjunction(children):
            return .all(children.map(\.certain))
            
        case let .disjunction(children):
            return .any(children.map(\.certain))
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    /// Where every formula holds: nested conjunctions flattened, those that always hold dropped, and never where one
    /// never holds.
    static func all(_ formulas: [TimeFormula]) -> TimeFormula {
        var children: [TimeFormula] = []
        for formula in formulas {
            switch formula {
            case let .conjunction(nested):
                children += nested
                
            case .disjunction where formula.isNever:
                return .never
                
            case let .atom(atom):
                children.append(atom.pieces.map { pieces in .disjunction(pieces.map { .atom($0) }) } ?? formula)
                
            default:
                children.append(formula)
            }
        }
        
        return children.count == 1 ? children[0] : .conjunction(children)
    }
    
    /// Where some formula holds: nested disjunctions flattened, those that never hold dropped, and always where one
    /// always holds.
    static func any(_ formulas: [TimeFormula]) -> TimeFormula {
        var children: [TimeFormula] = []
        for formula in formulas {
            switch formula {
            case let .disjunction(nested):
                children += nested
                
            case .conjunction where formula.isAlways:
                return .always
                
            case let .atom(atom):
                children += atom.pieces.map { pieces in pieces.map { .atom($0) } } ?? [formula]
                
            default:
                children.append(formula)
            }
        }
        
        return children.count == 1 ? children[0] : .disjunction(children)
    }
    
    /// The formula that holds where this one does not, with negation carried to the atoms (De Morgan), in size linear
    /// in this one's. An atom that cannot be negated fails as `.unknown`, and `.never` fails in every placement.
    func negation() -> TimeFormula {
        switch self {
        case let .atom(atom):
            guard !atom.isNever else { return .always }
            
            return .any(atom.negation().map { .atom($0) })
            
        case let .conjunction(children):
            return .any(children.map { $0.negation() })
            
        case let .disjunction(children):
            return .all(children.map { $0.negation() })
        }
    }
    
    /// The same formula with each atom replaced by the conjunction of those `replacement` gives; `nil` where it gives
    /// `nil` for one.
    func replacing(_ replacement: (TimeAtom) -> [TimeAtom]?) -> TimeFormula? {
        switch self {
        case let .atom(atom):
            return replacement(atom).map { atoms in .all(atoms.map { .atom($0) }) }
            
        case let .conjunction(children):
            var replaced: [TimeFormula] = []
            for child in children {
                guard let formula = child.replacing(replacement) else { return nil }
                
                replaced.append(formula)
            }
            
            return .all(replaced)
            
        case let .disjunction(children):
            var replaced: [TimeFormula] = []
            for child in children {
                guard let formula = child.replacing(replacement) else { return nil }
                
                replaced.append(formula)
            }
            
            return .any(replaced)
        }
    }
    
    /// The same formula with each node `numbers` holds read as its number there.
    func renumbered(_ numbers: [Int: Int]) -> TimeFormula {
        switch self {
        case let .atom(atom):
            return .atom(atom.renumbered(numbers))
            
        case let .conjunction(children):
            return .conjunction(children.map { $0.renumbered(numbers) })
            
        case let .disjunction(children):
            return .disjunction(children.map { $0.renumbered(numbers) })
        }
    }
    
    /// Its atoms and the disjunctions of more than one child, or of none, that a conjunction of it holds at its top:
    /// where it holds, every such atom holds and some child of each such disjunction does.
    func conjuncts() -> (atoms: [TimeAtom], disjunctions: [[TimeFormula]]) {
        switch self {
        case let .atom(atom):
            return (atoms: [atom], disjunctions: [])
            
        case let .conjunction(children):
            var atoms: [TimeAtom] = []
            var disjunctions: [[TimeFormula]] = []
            for child in children {
                if case let .atom(atom) = child {
                    atoms.append(atom)
                    continue
                }
                
                let split = child.conjuncts()
                atoms += split.atoms
                disjunctions += split.disjunctions
            }
            
            return (atoms: atoms, disjunctions: disjunctions)
            
        case let .disjunction(children):
            return (atoms: [], disjunctions: [children])
        }
    }
    
    // MARK: - Private
}
