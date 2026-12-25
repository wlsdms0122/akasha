//
//  TellingOrder.swift
//  Akasha
//

/// The order a history tells what is known in, in each branch: a telling has a rank there, a node that lies after those
/// of the tellings it comes after. A choice of one earlier telling for each telling has ranks exactly where it leaves
/// no ring. Only a telling that may lie in a ring has one, as any choice among the others leaves none. Where no teller
/// among those has more than one stage, personal order is that of world time, so all a teller tells rests on the first
/// coming to know that has an origin, one choice for each teller (`KnowingSupport`).
struct TellingOrder {
    // MARK: - Property
    /// By branch and event, then the index of the effect there.
    private let ranks: [String?: [String: [Int: TellingRank]]]
    
    // MARK: - Initializer
    init(canon: Canon, map: StageMap, table: PointTable) {
        var ranks: [String?: [String: [Int: TellingRank]]] = [:]
        for tellings in Self.known(Self.ringed(Self.tellings(of: canon))) {
            for branch in map.branches {
                let held = tellings.filter { map.branches(of: $0.event).contains(branch) }
                let supports = Self.supports(of: held, map: map.reading(in: branch), table: table)
                for telling in held {
                    ranks[branch, default: [:]][telling.event, default: [:]][telling.effect] = TellingRank(
                        node: table.makeNode(),
                        support: supports?[telling.teller]
                    )
                }
            }
        }
        
        self.ranks = ranks
    }
    
    // MARK: - Public
    /// The rank in `branch` of the telling of the event's effect at `effect`; `nil` where it can lie in no ring,
    /// whatever branches its tellings are in.
    func rank(of event: String, effect: Int, in branch: String?) -> TellingRank? {
        ranks[branch]?[event]?[effect]
    }
    
    // MARK: - Private
    /// Each telling of what is known. One with `way` is explained and rests on none, and one of an event selector tells
    /// no event before it starts.
    private static func tellings(of canon: Canon) -> [Telling] {
        canon.records.flatMap { record in
            (record.event?.effects ?? []).enumerated().compactMap { index, effect in
                guard case let .learns(learner, _, learning, .some(from), nil, false, _) = effect else { return nil }
                
                let knowledge: Knowledge
                switch learning {
                case let .event(event):
                    knowledge = .event(event)
                    
                case let .proposition(proposition):
                    knowledge = .proposition(proposition)
                    
                case .selected:
                    return nil
                }
                
                return Telling(
                    event: record.id,
                    effect: index,
                    learner: learner,
                    teller: from.entity,
                    knowledge: knowledge
                )
            }
        }
    }
    
    /// Those left once each whose teller is told by none left, or whose learner tells none left, is taken away: every
    /// telling of a ring is, and what lies between two rings.
    private static func ringed(_ tellings: [Telling]) -> [Telling] {
        var left = tellings
        var count = 0
        repeat {
            count = left.count
            let told = Dictionary(grouping: left, by: \.learner)
            let telling = Dictionary(grouping: left, by: \.teller)
            left = left.filter { one in
                let isTold = told[one.teller]?.contains { $0.knowledge == one.knowledge } == true
                let isPassedOn = telling[one.learner]?.contains { $0.knowledge == one.knowledge } == true
                
                return isTold && isPassedOn
            }
        } while left.count < count
        
        return left
    }
    
    /// The tellings of each thing known.
    private static func known(_ tellings: [Telling]) -> [[Telling]] {
        var known: [[Telling]] = []
        for telling in tellings {
            if let index = known.firstIndex(where: { $0[0].knowledge == telling.knowledge }) {
                known[index].append(telling)
            } else {
                known.append([telling])
            }
        }
        
        return known
    }
    
    /// What each teller of the tellings rests on in the branch `map` reads in; `nil` where one of them has more than
    /// one stage on a line there, or a lived stretch.
    private static func supports(
        of tellings: [Telling],
        map: StageMap,
        table: PointTable
    ) -> [String: KnowingSupport]? {
        var supports: [String: KnowingSupport] = [:]
        for teller in tellings.map(\.teller) where supports[teller] == nil {
            let readings = map.readingsOnLines(of: teller)
            guard
                readings.count == 1,
                readings[0].branch == map.branch,
                map.lines(of: readings[0].key)?.count == 1,
                map.frames[readings[0].key]?.stretches.isEmpty == true
            else {
                return nil
            }
            
            supports[teller] = KnowingSupport(
                stage: readings[0].key,
                instant: table.makeNode(),
                rank: table.makeNode()
            )
        }
        
        return supports
    }
}
