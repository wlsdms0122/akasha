//
//  PointWindow.swift
//  Akasha
//

/// The instants one time form allows a point: from `lower` up to `upper`, where `conditions` hold too. `definitions`
/// place the nodes the edges lean on, such as the granule holding an anchor, and hold in every placement, so they hold
/// on both sides. A point lies outside past an edge or where one of `exclusions` holds; a form whose outside is not
/// one of these is not `isComplementable`, and its outside is a condition the atoms cannot state.
struct PointWindow {
    // MARK: - Property
    let definitions: [TimeAtom]
    let conditions: [TimeAtom]
    let exclusions: [[TimeAtom]]
    let lower: WindowEdge?
    let upper: WindowEdge?
    let isComplementable: Bool
    
    // MARK: - Initializer
    init(
        definitions: [TimeAtom] = [],
        conditions: [TimeAtom] = [],
        exclusions: [[TimeAtom]] = [],
        lower: WindowEdge?,
        upper: WindowEdge?,
        isComplementable: Bool = true
    ) {
        self.definitions = definitions
        self.conditions = conditions
        self.exclusions = exclusions
        self.lower = lower
        self.upper = upper
        self.isComplementable = isComplementable
    }
    
    /// A form whose numbers leave `Int`'s range, which no placement meets, inside or out.
    init(overflow: TimeOverflow) {
        self.init(conditions: [.never], lower: nil, upper: nil, isComplementable: false)
    }
    
    // MARK: - Public
    func membership(of point: Int) -> [TimeAtom] {
        var atoms = definitions + conditions
        do {
            if let lower {
                atoms.append(try lower.atom(of: point, isLower: true))
            }
            if let upper {
                atoms.append(try upper.atom(of: point, isLower: false))
            }
        } catch {
            return [.never]
        }
        
        return atoms
    }
    
    /// The ways `point` lies outside; `.unknown` where they are not known.
    func complement(of point: Int) -> [[TimeAtom]] {
        guard isComplementable else { return [definitions + [.unknown]] }
        
        var ways = exclusions
        do {
            if let lower {
                ways.append([try lower.outside(of: point, isLower: true)])
            }
            if let upper {
                ways.append([try upper.outside(of: point, isLower: false)])
            }
        } catch {
            return [[.never]]
        }
        
        return ways.map { definitions + $0 }
    }
    
    // MARK: - Private
}
