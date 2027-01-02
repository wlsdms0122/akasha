//
//  WhereaboutsReader.swift
//  Akasha
//

/// Reads `located` in the stage the reference means: `false` where none holds the instant, `true` where a stay at a
/// place `place` contains holds it, `false` where a stay elsewhere lies nearer than the travel time, and otherwise the
/// stage's position (`PositionBook`). Each polarity is written on its own; the holding side reads the weakest travel
/// time a trip may have, the failing side the strongest. A mover's stays, and a stay at a place that may move, are read
/// through truth nodes (`TruthDefinitions`).
struct WhereaboutsReader {
    // MARK: - Property
    private let stays: StayTable
    private let map: StageMap
    private let stageReader: StageTimeReader
    private let containment: PlaceContainment
    private let travel: TravelTime
    private let choices: ChoiceTable
    private let reader: TimeFormReader
    private let table: PointTable
    /// The positions every reading reads, and the rules that bind them.
    private let book: PositionBook
    /// What reads where a position leads into a loose place.
    let deferred: DeferredReadings
    private let settled: SettledExistence
    
    /// The branch it reads in; `nil` in a world without branches.
    var branch: String? {
        choices.branch
    }
    
    // MARK: - Initializer
    init(
        stays: StayTable,
        map: StageMap,
        stageReader: StageTimeReader,
        containment: PlaceContainment,
        travel: TravelTime,
        choices: ChoiceTable,
        reader: TimeFormReader,
        table: PointTable,
        book: PositionBook,
        deferred: DeferredReadings,
        settled: SettledExistence
    ) {
        self.stays = stays
        self.map = map
        self.stageReader = stageReader
        self.containment = containment
        self.travel = travel
        self.choices = choices
        self.reader = reader
        self.table = table
        self.book = book
        self.deferred = deferred
        self.settled = settled
    }
    
    // MARK: - Public
    /// The constraints `located` makes, or its negation, with the definitions of the nodes its reading makes;
    /// `.unknown` where it is not read.
    func constraints(
        of entity: String,
        stage: String?,
        place: String,
        at moment: Moment,
        isNegated: Bool
    ) -> [TimeConstraint] {
        if isNegated, moment.isWindow {
            guard let window = stageReader.window(of: moment), containment.run(of: place) != nil else {
                return [.unknown]
            }
            guard entity != place else {
                // A place is at itself wherever it exists.
                return stageReader.constraints(of: .exists(entity: entity, stage: stage, at: moment), isNegated: true)
            }
            
            return failing(entity, stage: stage, place: place, at: moment, over: window)
        }
        guard
            let point = stageReader.point(of: moment, isNegated: isNegated),
            containment.run(of: place) != nil
        else {
            return [.unknown]
        }
        
        let anchor = anchor(of: moment)
        settled.place(point.node, by: point.atoms)
        
        return located(entity, stage: stage, place: place, at: point, anchor: anchor, isNegated: isNegated).constraints
    }
    
    /// What binds the position of each stage of the place at the anchor `moment` names, as every history does, with the
    /// definitions of the nodes its reading makes; none for a place whose position decides nothing.
    func positioning(_ place: String, at moment: Moment) -> [TimeConstraint] {
        guard containment.run(of: place) != nil else { return [] }
        
        return map.stages(meant: place, stage: nil, at: nil).flatMap { positioning(of: $0, at: moment) }
    }
    
    /// What binds the position of the stage at the anchor `moment` names, as every history does, with the definitions
    /// of the nodes its reading makes; none for one of a place whose position decides nothing.
    func positioning(of key: StageKey, at moment: Moment) -> [TimeConstraint] {
        guard
            let anchor = anchor(of: moment),
            let point = stageReader.point(of: moment, isNegated: false)
        else {
            return []
        }
        
        let reader = reader(at: point.node, anchor: anchor)
        let agreement = reader.position(of: key)?.agreement
        
        return [agreement].compactMap { $0 } + reader.definitions.constraints
    }
    
    /// Where the stay is what puts the entity in `place` at `moment`: the reference to the entity means the stage
    /// `key` there, the stay is of it and holds the instant, and `place` contains the stay's place then. With the
    /// definitions of the nodes the reading makes; `.unknown` where it is not read.
    func putting(
        _ stay: Whereabout,
        of key: StageKey,
        stage: String?,
        in place: String,
        at moment: Moment
    ) -> [TimeConstraint] {
        guard
            let point = stageReader.point(of: moment, isNegated: false),
            containment.run(of: place) != nil
        else {
            return [.unknown]
        }
        
        settled.place(point.node, by: point.atoms)
        let (pick, agreement) = map.pick(of: key.entity, stage: stage, at: point.node)
        guard pick.stages.contains(key) else { return [.never] }
        
        let reader = reader(at: point.node, anchor: anchor(of: moment))
        let position = reader.position(of: key)
        let put: TimeConstraint
        switch fixed(place, stay, key, within: reader) {
        case true?:
            put = meaning(stay, key, isNegated: false).and(stay.inside(point.node))
            
        case false?:
            return [.never]
            
        case nil:
            put = putting(stay, key, in: place, within: reader, isNegated: false)
        }
        let meant = TimeConstraint(point.atoms + stageReader.meaning(key, by: pick, at: point.node))
        let result = meant.and(put).and(position?.agreement ?? .always).and(agreement)
        
        return DefinitionalForm(result, definitions: reader.definitions.constraints).constraints
    }
    
    /// The places that contain the stay's place other than itself at each instant of the stay in every history, and
    /// those that may at some instant of some history.
    func containers(of stay: Whereabout) -> (fixed: [String], moving: [String]) {
        if isStill(over: stay) {
            return (fixed: containment.containers(of: stay.place), moving: [])
        }
        let fixed = containment.fixedContainers(of: stay.place)
        
        return (fixed: fixed, moving: containment.possibleContainers(of: stay.place).filter { !fixed.contains($0) })
    }
    
    /// Where the stage holds an instant of the event at which `located` of it at `place` is `true`, or, without a
    /// place, any instant of it, as a stage may take part in an event with `others`: the instant and the position then
    /// are the event's presence of the stage (`ChoiceTable`), read in the book. `.unknown` where the place is not read.
    /// With the definitions of the nodes the reading makes.
    func present(_ key: StageKey, at event: String, place: String?) -> DefinitionalForm {
        let from = table.node(.event(event, .start))
        let to = table.node(.event(event, .end))
        let presence = choices.presence(of: key, at: event)
        let node = presence.instant
        let held = TimeConstraint([
            .difference(from: node, to: from, most: Bound(0)),
            .difference(from: to, to: node, most: Bound(0))
        ] + map.holding(key, from: node, to: node))
        guard let place, key.entity != place else { return DefinitionalForm(held) }
        guard containment.run(of: place) != nil else { return DefinitionalForm(.unknown) }
        
        let reader = reader(at: node, anchor: nil)
        let read = book.position(
            of: key,
            at: node,
            anchor: nil,
            given: presence.position,
            in: choices.branch,
            allowing: stageReader.allowing(_:at:)
        )
        if let read {
            reader.place(read.position, of: key, allowed: read.allowed)
            reader.definitions.hold(read.agreement.definitions, named: ["met", String(read.position)])
        }
        let result = held
            .and(holding(key, place: place, at: read?.position, within: reader))
            .and(read?.agreement.constraint ?? .always)
        
        return DefinitionalForm(result, definitions: reader.definitions.constraints)
    }
    
    /// Where the participant entry `reference` means the stage, or, negated, where it means another.
    func meaning(_ key: StageKey, by reference: EventReference, isNegated: Bool) -> TimeConstraint {
        stageReader.meaning(key, by: reference, isHeld: true, isNegated: isNegated)
    }
    
    /// Where the two stays of the stage fail `travel` in one history, or, negated, where they do not. In each order,
    /// the earlier ending by the later's start, the later rules out the stage at the earlier's place at its end as it
    /// rules out `located` (`nearness`), the trip having the later's means where no other stay lies between; where
    /// neither ends by the other's start, neither place contains the other at an end of either. No explained move lies
    /// between.
    func travelling(_ pair: StayPair, of key: StageKey, isNegated: Bool) -> [TimeConstraint] {
        let (first, second) = (pair.first, pair.second)
        let ends = [first.from, first.to, second.from, second.to].compactMap { $0 }
        guard let node = ends.first else { return [.unknown] }
        
        let root = reader(at: node, anchor: nil)
        var ordered = isNegated ? TimeConstraint.always : .never
        var orders = TimeConstraint.never
        for (earlier, later) in [(first, second), (second, first)] {
            guard let ending = earlier.ending, let start = later.from else { continue }
            
            let order = TimeConstraint(ending.atoms + [.difference(from: start, to: ending.node, most: Bound(0))])
            orders = orders.or(order)
            let means = means(of: later, after: ending.node, among: pair.others, key)
            let near = nearness(
                of: later,
                key,
                to: earlier.place,
                within: root.reading(at: ending.node),
                means: means,
                isNegated: isNegated
            )
            ordered = isNegated ? ordered.and(order.negation().or(near)) : ordered.or(order.and(near))
        }
        var shared = isNegated ? TimeConstraint.always : .never
        var apart = isNegated ? TimeConstraint.never : .always
        for end in ends {
            let reader = root.reading(at: end)
            let trip = (stay: reader, place: reader)
            let near = nearness(of: second, key, to: first.place, within: reader, means: .none, isNegated: isNegated)
            if isNegated {
                shared = shared.and(first.outside(end).or(second.outside(end)).or(near))
                apart = apart.or(nesting(first.place, second.place, on: trip))
            } else {
                shared = shared.or(first.inside(end).and(second.inside(end)).and(near))
                apart = apart.and(self.apart(first.place, second.place, on: trip))
            }
        }
        if first.means != nil || second.means != nil {
            // A trip without a means takes as long whichever way the stays touch, one with a means only the one way.
            shared = isNegated ? shared.or(orders) : shared.and(orders.negation())
        }
        let meant = meaning(first, key, isNegated: isNegated)
        let crossed = crossing(pair.stays, key, isNegated: !isNegated)
        let result = isNegated
            ? meant.or(meaning(second, key, isNegated: true)).or(crossed).or(ordered.and(apart.or(shared)))
            : meant.and(meaning(second, key, isNegated: false)).and(crossed).and(ordered.or(apart.and(shared)))
        
        return DefinitionalForm(result, definitions: root.definitions.constraints).constraints
    }
    
    /// Where the trip between the two stays of the stage needs no route: one of them holds no instant, an explained
    /// move lies between them, or one of their places contains the other at the instant the trip leaves or the instant
    /// it arrives, in each order where the earlier ends by the later's start, and where they share an instant, at an
    /// end of either both hold.
    func explaining(_ pair: StayPair, of key: StageKey) -> [TimeConstraint] {
        let (first, second) = (pair.first, pair.second)
        let ends = [first.from, first.to, second.from, second.to].compactMap { $0 }
        guard let node = ends.first else { return [.unknown] }
        
        let root = reader(at: node, anchor: nil)
        var result = crossing(pair.stays, key, isNegated: false)
            .or(first.nonempty(isNegated: true))
            .or(second.nonempty(isNegated: true))
        for (earlier, later) in [(first, second), (second, first)] {
            guard let ending = earlier.ending, let start = later.from else { continue }
            
            let order = TimeConstraint(ending.atoms + [.difference(from: start, to: ending.node, most: Bound(0))])
            let trip = (stay: root.reading(at: ending.node), place: root.reading(at: start))
            result = result.or(order.and(nesting(earlier.place, later.place, on: trip)))
        }
        for end in ends {
            let reader = root.reading(at: end)
            let nested = nesting(first.place, second.place, on: (stay: reader, place: reader))
            result = result.or(first.inside(end).and(second.inside(end)).and(nested))
        }
        
        return DefinitionalForm(result, definitions: root.definitions.constraints).constraints
    }
    
    /// Where a trip between the two stays of the stage has a travel time of at most `most`, the time of a route, and,
    /// given `route`, one that takes that time gives it. A trip leaves one stay's end and arrives at the other's start,
    /// in each order where the first ends by the other's start, and either way, with no means, where neither does. Read
    /// for a pair that fails in every history, where neither place contains the other at the trip's instants.
    func carrying(_ pair: StayPair, of key: StageKey, within most: Bound, by route: Int?) -> [TimeConstraint] {
        let ends = [pair.first.from, pair.first.to, pair.second.from, pair.second.to].compactMap { $0 }
        guard let node = ends.first else { return [.unknown] }
        
        let root = reader(at: node, anchor: nil)
        let held = travel.routes.indices.filter { travel.routes[$0].holds(in: travel.branch) }
        func isFaster(_ index: Int) -> Bool {
            travel.isBelow(travel.least(ofRoute: index), most)
        }
        func isSlower(_ index: Int) -> Bool {
            travel.isBelow(most, travel.least(ofRoute: index))
        }
        var result = TimeConstraint.never
        for (earlier, later) in [(pair.first, pair.second), (pair.second, pair.first)] {
            guard let ending = earlier.ending, let start = later.from else { continue }
            
            let order = TimeConstraint(ending.atoms + [.difference(from: start, to: ending.node, most: Bound(0))])
            var overlap = TimeConstraint(ending.atoms).and(order.negation())
            if let from = earlier.from, let laterEnding = later.ending {
                let before = TimeAtom.difference(from: from, to: laterEnding.node, most: Bound(0))
                overlap = overlap.and(TimeConstraint(laterEnding.atoms + [before]).negation())
            }
            let side = TripSide(leave: ending.node, arrive: start, means: .none, atoms: [])
            let trip = (stay: root.reading(at: ending.node), place: root.reading(at: start))
            let places = (earlier.place, later.place)
            func bounded(_ routes: [Int], isNegated: Bool) -> TimeConstraint {
                self.led(by: routes, of: key, places, on: trip, side, isBounding: true, isNegated: isNegated)
            }
            func led(_ routes: [Int], isNegated: Bool) -> TimeConstraint {
                self.led(by: routes, of: key, places, on: trip, side, isBounding: false, isNegated: isNegated)
            }
            func giving(_ index: Int, among kind: [Int]) -> TimeConstraint {
                let slower = kind.filter(isSlower)
                let bounding = bounded([index], isNegated: false).and(bounded(slower, isNegated: true))
                
                return bounded(kind.filter { !isFaster($0) }, isNegated: false)
                    .and(led([index], isNegated: false).or(bounding))
                    .and(led(kind.filter(isFaster), isNegated: true))
            }
            func within(_ kind: [Int]) -> TimeConstraint {
                let quick = led(kind.filter { !isSlower($0) }, isNegated: false)
                
                return bounded(kind, isNegated: false)
                    .and(quick.or(bounded(kind.filter(isSlower), isNegated: true)))
            }
            let general = held.filter { travel.routes[$0].means == nil }
            let isGeneral = route.map { travel.routes[$0].means == nil } ?? true
            let byGeneral = route.map { isGeneral ? giving($0, among: general) : .never } ?? .always
            let alone = within(general)
            let withoutMeans = alone.and(byGeneral)
            var carried = withoutMeans
            if case let .given(means, has, lacks) = means(of: later, after: ending.node, among: pair.others, key) {
                // The greater of the two kinds' least is at most `most` where each is, or has no route bounding.
                let kind = held.filter { travel.routes[$0].means == means }
                let byKind = route.map { index in
                    travel.routes[index].means == means ? giving(index, among: kind) : byGeneral
                } ?? .always
                let both = alone.or(bounded(general, isNegated: true))
                    .and(within(kind).or(bounded(kind, isNegated: true)))
                    .and(bounded(general, isNegated: false).or(bounded(kind, isNegated: false)))
                    .and(byKind)
                carried = lacks.and(withoutMeans).or(has.and(both))
            }
            result = result.or(order.and(carried)).or(overlap.and(withoutMeans))
        }
        
        return DefinitionalForm(result, definitions: root.definitions.constraints).constraints
    }
    
    /// Where `located` of a mover at `place` holds at the reader's instant, or fails: in the stage a reference to the
    /// mover means there, its stays and its position are read as anyone's, the places of its stays through `reader`.
    func placing(
        _ mover: String,
        in place: String,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        let node = reader.node
        let (pick, agreement) = map.pick(of: mover, stage: nil, at: node)
        var result = TimeConstraint.never
        if isNegated {
            result = missing(pick.stages, at: node)
        }
        for key in pick.stages {
            // The position agrees with the stage's other positions.
            let position = reader.readsPositions ? reader.position(of: key) : nil
            let body = isNegated
                ? failing(key, place: place, at: position?.node, within: reader)
                : holding(key, place: place, at: position?.node, within: reader)
            let meant = TimeConstraint(stageReader.meaning(key, by: pick, at: node))
            result = result.or(meant.and(body).and(position?.agreement ?? .always))
        }
        
        return result.and(agreement)
    }
    
    /// Where `place` contains the loose place at the reader's instant, or does not: the loose place exists, and either
    /// the one its `within` names does, and `place` contains that, or that one does not, and the position is a place
    /// `place` contains. What binds the position holds where it is read alone.
    func placing(
        loose: String,
        in place: String,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        let node = reader.node
        guard
            let parent = containment.parent(of: loose),
            let key = map.stages(meant: loose, stage: nil, at: nil).first
        else {
            return isNegated ? .always : .never
        }
        
        let exists = existing(parent, at: node)
        var result = exists.and(isNegated ? reader.failing(place, parent) : reader.holding(place, parent))
        if !reader.readsPositions || place == parent {
            // A place that does not exist contains nothing.
            result = isNegated ? result.or(exists.negation()) : result
        } else if let read = reader.position(loose: key) {
            var positioned = reader.position(read.node, of: loose, in: place, excluding: loose, isNegated: isNegated)
            let refuting = reader.basis == .located
                ? refuted(key, in: place, within: reader, isNegated: !isNegated)
                : []
            for refuted in refuting {
                positioned = isNegated ? positioned.or(refuted) : positioned.and(refuted)
            }
            result = result.or(exists.negation().and(positioned).and(read.condition))
        }
        let isThere = existing(loose, at: node)
        
        return isNegated ? result.or(isThere.negation()) : result.and(isThere)
    }
    
    /// Notes that `reader` asks whether the position of `entity` lies in `place`, or whether it does not. The second
    /// asks for the loose places a trip from the one their `within` names may take too long to reach it: where it lies
    /// in such a one it may be out of `place` for that alone, where its stay rules that one out there. By the links
    /// alone no trip keeps one out.
    func ask(_ place: String, of entity: String, within reader: ContainmentReader, isNegated: Bool) {
        guard isNegated else { return deferred.ask(place) }
        guard reader.basis == .located else { return }
        
        deferred.ask(out: place, of: entity, at: reader.node, in: branch) {
            var others = containment.loose
            if case let .mover(mover) = containment.climb(from: place, to: nil),
                case let .loose(outer) = containment.onward(from: mover) {
                others.remove(outer)
            }
            var reaches: [String: Bound] = [:]
            for parent in Set(others.compactMap(containment.parent)) {
                reaches[parent] = travel.longestReach(from: parent, to: place)
            }
            var kept: [String: (key: StageKey, parent: String, reach: Bound)] = [:]
            for loose in others {
                guard
                    let parent = containment.parent(of: loose),
                    let reach = reaches[parent],
                    let key = map.stages(meant: loose, stage: nil, at: nil).first
                else {
                    continue
                }
                
                kept[loose] = (key: key, parent: parent, reach: reach)
            }
            let mayKeep = { [self, kept] (loose: String, node: Int) in
                guard let (key, parent, reach) = kept[loose] else { return TimeConstraint.never }
                
                return stays(of: key)
                    .reduce(TimeConstraint.never) { $0.or($1.inside(node, margin: reach)) }
                    .and(existing(parent, at: node).negation())
            }
            
            return (loose: Set(kept.keys), mayKeep: mayKeep, read: { [self, kept] loose, node, definitions in
                guard let (key, parent, _) = kept[loose] else { return .never }
                
                // While the parent exists it lies there, and not by its position.
                let isLeft = existing(parent, at: node).negation()
                let reader = reader.reading(at: node).reading(into: definitions)
                
                return refuted(key, in: place, within: reader, isNegated: false)
                    .reduce(TimeConstraint.never) { $0.or($1) }
                    .and(isLeft)
            })
        }
    }
    
    /// Where the place exists at `node`.
    func existing(_ place: String, at node: Int) -> TimeConstraint {
        existing(place, from: node, to: node)
    }
    
    /// The node of the position of the stage at the instant `node`, the point of `anchor` where it is one, where it
    /// agrees with the stage's other positions and meets the rules that bind them (`PositionBook`), and, where the book
    /// makes it, where it lies: somewhere no record names or at a place that exists there; `nil` for a place whose
    /// position decides nothing.
    func position(
        of key: StageKey,
        at node: Int,
        anchor: TimePoint?
    ) -> PositionBook.Entry? {
        book.position(of: key, at: node, anchor: anchor, in: choices.branch, allowing: stageReader.allowing(_:at:))
    }
    
    /// No history puts a place inside a place it contains: at the instant `node`, each stay of a stage of a place at a
    /// place in another mover's tree, where it is of the stage and holds `node`, ranks the place at most at that mover
    /// (`PositionBook.rank(of:at:in:)`), and a position ranks it below (`ranked(_:in:below:of:at:)`). Ranks of a place
    /// at two instants agree where the instants are one (`rank(of:at:)`). A cycle with a position has no ranks, one
    /// without a cycle has. With the movers ranked.
    func ranking(at node: Int) -> (constraints: [TimeConstraint], ranked: Set<String>) {
        var constraints: [TimeConstraint] = []
        var ranked: Set<String> = []
        func rank(_ mover: String, in place: String, unless unheld: @autoclosure () -> TimeConstraint) {
            guard case let .mover(outer) = containment.climb(from: place, to: nil), outer != mover else { return }
            
            let rank = book.rank(of: mover, at: node, in: choices.branch).node
            constraints.append(ranking(rank, below: outer, at: node, isStrict: false, or: unheld()))
            ranked.formUnion([mover, outer])
        }
        for mover in containment.movers.sorted(by: { $0.utf8.lexicographicallyPrecedes($1.utf8) }) {
            if containment.isWithinParent(mover), let parent = containment.parent(of: mover) {
                rank(mover, in: parent, unless: put(mover, in: parent, at: node).negation())
                continue
            }
            for key in map.stages(meant: mover, stage: nil, at: nil) {
                for stay in stays(of: key) where stay.place != mover {
                    rank(mover, in: stay.place, unless: meaning(stay, key, isNegated: true).or(stay.outside(node)))
                }
            }
        }
        
        return (constraints: constraints, ranked: ranked)
    }
    
    /// Where the rank of the mover at `node` agrees with its ranks at the instants read before.
    func rank(of mover: String, at node: Int) -> [TimeConstraint] {
        book.rank(of: mover, at: node, in: choices.branch).agreement
    }
    
    /// That the position `position` of the stage at the instant `node`, where it is one of the places numbered `run`,
    /// all in the tree of the mover `outer`, and may place the place there, ranks the place below that mover
    /// (`ranking(at:)`): where the stage holds the instant, and no lasting stay does (`placed(_:at:isNegated:)`) or, of
    /// a loose place, the one its `within` names does not exist (`placing(loose:in:within:isNegated:)`).
    func ranked(
        _ position: Int,
        in run: ClosedRange<Int>,
        below outer: String,
        of key: StageKey,
        at node: Int
    ) -> [TimeConstraint] {
        let rank = book.rank(of: key.entity, at: node, in: choices.branch)
        let above = book.rank(of: outer, at: node, in: choices.branch)
        let unheld = TimeConstraint(map.holding(key, from: node, to: node)).negation()
        let parent = containment.loose.contains(key.entity) ? containment.parent(of: key.entity) : nil
        let outside = unheld
            .or(parent.map { put(key.entity, in: $0, at: node) } ?? placed(key, at: node, isNegated: true))
            .or(ChoiceTable.position(position, in: run, isNegated: true))
        
        return [ranking(rank.node, below: outer, at: node, isStrict: true, or: outside)]
            + rank.agreement + above.agreement
    }
    
    /// The constraints that no history puts a place inside a place it contains, for each stay of a place the event
    /// gives in the branch read, and each a `within` gives from a stage the event starts: where the stay is of a stage
    /// of the place, at its first instant the place does not contain the stay's place. A cycle of stays at an instant
    /// has a latest-starting stay among its links, and the others hold at its start, so the starts are enough. A stay
    /// that begins with a stage of its place starts no later than the next link, a stay of that stage.
    func cycles(at event: String) -> [TimeConstraint] {
        let start = table.node(.event(event, .start))
        var constraints: [TimeConstraint] = []
        for entity in stays.entities where containment.movers.contains(entity) {
            for key in map.stages(meant: entity, stage: nil, at: nil) {
                let given = stays(of: key).filter { $0.event == event || ($0.event == nil && $0.start == start) }
                for stay in given where stay.place != entity {
                    guard let from = stay.from, case .mover = containment.climb(from: stay.place, to: entity) else {
                        continue
                    }
                    
                    let reader = reader(at: from, anchor: nil)
                    let apart = reader.failing(entity, stay.place)
                    constraints.append(meaning(stay, key, isNegated: true).or(apart))
                    constraints += reader.definitions.constraints
                }
            }
        }
        
        return constraints
    }
    
    /// The constraints that place the nodes at which the lasting stays of places begin and end, in the branch read
    /// (`StayTable`), for each the event gives, and each a `within` gives that the event may begin or end. A stay
    /// begins at the later of its own start and that of its place's stage, and ends as `ends(of:at:by:_:_:)` gives, or
    /// lasts past every instant.
    func bounds(at event: String) -> [TimeConstraint] {
        var constraints: [TimeConstraint] = []
        for entity in stays.movers(boundedBy: event).sorted(by: { $0.utf8.lexicographicallyPrecedes($1.utf8) }) {
            for key in map.stages(meant: entity, stage: nil, at: nil) {
                let held = stays(of: key).filter(\.isLasting)
                for stay in held where stay.event == nil || stay.event == event {
                    if let from = stay.from, let start = stay.start, let begins = stay.container?.start,
                        from != start, from != begins {
                        constraints += [
                            TimeConstraint([
                                .difference(from: from, to: start, most: Bound(0)),
                                .difference(from: from, to: begins, most: Bound(0))
                            ]),
                            TimeConstraint(alternatives: [
                                [.difference(from: start, to: from, most: Bound(0))],
                                [.difference(from: begins, to: from, most: Bound(0))]
                            ])
                        ]
                    }
                    let stops = [map.frame(of: key, in: map.branch)?.stop, stay.container?.stop].compactMap { $0 }
                    guard let ending = stay.ending, !stops.contains(ending.node) else { continue }
                    
                    let moves = moves(of: key).filter { $0.event != stay.event }
                    constraints += ends(of: stay, at: ending, by: moves, stops, key)
                }
            }
        }
        
        return constraints
    }
    
    // MARK: - Private
    /// Where `located` of the entity at `place` holds at the instant `point`, that of `anchor` where it is one, or
    /// fails, with the definitions of the nodes its reading makes.
    private func located(
        _ entity: String,
        stage: String?,
        place: String,
        at point: StagePoint,
        anchor: TimePoint?,
        isNegated: Bool
    ) -> DefinitionalForm {
        let (pick, agreement) = map.pick(of: entity, stage: stage, at: point.node)
        var result = TimeConstraint.never
        if isNegated {
            result = missing(pick.stages, at: point.node)
        }
        let reader = reader(at: point.node, anchor: anchor)
        for key in pick.stages {
            var body = isNegated ? TimeConstraint.never : .always
            if entity != place {
                // The position agrees with the stage's other positions.
                let read = reader.position(of: key)
                body = isNegated
                    ? failing(key, place: place, at: read?.node, within: reader)
                    : holding(key, place: place, at: read?.node, within: reader)
                body = body.and(read?.agreement ?? .always)
            }
            let meant = stageReader.meaning(key, by: pick, at: point.node)
            result = result.or(TimeConstraint(point.atoms + meant).and(body))
        }
        if entity != place {
            result = result.and(valued(entity, stage: stage, place: place, within: reader, isNegated: isNegated))
        }
        
        return DefinitionalForm(result.and(agreement), definitions: reader.definitions.constraints)
    }
    
    /// Holds where the value of `located` at the reader's instant, one node for every reading of it
    /// (`PositionBook.value(ofLocated:stage:at:when:in:)`), is `true`, or, negated, `false`, so that a search tells two
    /// readings apart without trying the ways of either. What is in `place` is in the places that contain it at every
    /// instant (`PlaceContainment.fixedContainers(of:)`), whatever else moves. Always in a world without movers, where
    /// each reading comes to the position itself.
    private func valued(
        _ entity: String,
        stage: String?,
        place: String,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        guard !containment.movers.isEmpty else { return .always }
        
        let places = [place] + (isNegated ? [] : containment.fixedContainers(of: place))
        let values = places.map { place in
            book.value(ofLocated: entity, stage: stage, at: place, when: reader.node, in: branch)
        }
        
        return reader.definitions.truth(of: values, isNegated: isNegated)
    }
    
    /// Where the loose or mortal place `place` is in `parent`, the one its `within` names: where both exist. Where its
    /// lasting stay ends says so too, but by constraints of other records, which a refusal may leave out.
    private func put(_ place: String, in parent: String, at node: Int) -> TimeConstraint {
        existing(place, at: node).and(existing(parent, at: node))
    }
    
    /// Where none of the stages holds the instant `node`.
    private func missing(_ stages: [StageKey], at node: Int) -> TimeConstraint {
        TimeConstraint(alternatives: stages.map { map.holding($0, from: node, to: node) }).negation()
    }
    
    /// Where `located` fails at every instant of a window. Where the reference and each mover on the way to `place` may
    /// mean one stage alone, each stay of it at a place `place` may contain misses the window, one whose place lies in
    /// a mover read through the mover's chain of stays (`chained`), and the stage's position fails at each instant of
    /// it, a rule of the book. Otherwise it fails in the stage a history means at each (`shared`).
    private func failing(
        _ entity: String,
        stage: String?,
        place: String,
        at moment: Moment,
        over window: StageWindow
    ) -> [TimeConstraint] {
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        let movers = carriers(of: stages, to: place)
        let read = stages + movers.sorted().flatMap { map.stages(meant: $0, stage: nil, at: nil) }
        guard read.count == movers.count + 1, let key = stages.first else {
            return shared(entity, stage: stage, place: place, at: moment, over: window, through: movers)
        }
        guard let frame = map.frames[key] else { return [TimeConstraint(window.definitions)] }
        
        // The definitions of the nodes the readings make lie at the top, so the rules read the nodes as well.
        var constraints = [TimeConstraint(window.definitions)]
        let within = window.within(frame)
        for stay in stays(of: key) where isMet(place, stay, key) {
            let outside = misses(within, stay)
            constraints += outside.definitions
            let missed = outside.constraint.or(meaning(stay, key, isNegated: true))
            guard
                stay.place != key.entity,
                case let .mover(mover) = containment.climb(from: stay.place, to: place)
            else {
                constraints.append(missed)
                continue
            }
            
            constraints += chained(place, over: within, through: [stay], missed: missed, mover: mover)
        }
        let rule = PositionRule { [self] node, anchor, position in
            missing(place, over: within, of: key, through: [], at: node, anchor: anchor, position: position)
        }
        
        return constraints + book.binding(key, in: choices.branch, by: rule)
    }
    
    /// Where `located` fails at every instant of a window in the stage the entity's reference, and each of `movers` on
    /// the way to `place`, means there: at each instant a stage is picked or a position read, and at every other, where
    /// no stay puts the entity in `place` in each choice of the stages (`SharedStageReader`).
    private func shared(
        _ entity: String,
        stage: String?,
        place: String,
        at moment: Moment,
        over window: StageWindow,
        through movers: Set<String>
    ) -> [TimeConstraint] {
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        let rule = WindowRule(
            truth: table.makeNode(),
            entities: movers.filter { map.stages(meant: $0, stage: nil, at: nil).count > 1 }
                .union(stages.count > 1 ? [entity] : []),
            moment: moment,
            window: window,
            held: { [self] choice in
                let key = stages.count > 1 ? choice[entity]?.held : stages.first
            
                return key.map { instants(of: $0, in: place, among: choice) } ?? .none
            },
            reader: reader
        ) { [self] node in
            let point = StagePoint(node: node, atoms: [])
            
            return located(entity, stage: stage, place: place, at: point, anchor: anchor(at: node), isNegated: true)
        }
        let forms = SharedStageReader(map: map, reader: reader).constraints(binding: rule)
        let positions = PositionRule { node, _, _ in rule.meeting(node) }
        let read = stages + movers.sorted().flatMap { map.stages(meant: $0, stage: nil, at: nil) }
        
        return [TimeConstraint(window.definitions)] + forms.flatMap(\.constraints) + read.flatMap { key in
            book.binding(key, in: choices.branch, by: positions)
        }
    }
    
    /// The movers whose position decides whether a stay of one of `stages` is in `place`: each a stay's place lies in,
    /// and so on through its own stays.
    private func carriers(of stages: [StageKey], to place: String, passed: Set<String> = []) -> Set<String> {
        var movers: Set<String> = []
        for key in stages {
            for stay in stays(of: key) where stay.place != key.entity {
                guard
                    case let .mover(mover) = containment.climb(from: stay.place, to: place),
                    !passed.contains(mover),
                    movers.insert(mover).inserted
                else {
                    continue
                }
                
                let next = map.stages(meant: mover, stage: nil, at: nil)
                movers.formUnion(carriers(of: next, to: place, passed: passed.union(movers)))
            }
        }
        
        return movers
    }
    
    /// The instants at which a stay of the stage puts it in `place`: those of a stay at a place `place` contains, and
    /// those of one at a place in a mover at which the mover is in `place`, read in the stage `choice` gives where it
    /// may mean several, and in none where that gives none. A walk back to a mover on it is a cycle, which no history
    /// has (`cycles(at:)`).
    private func instants(
        of key: StageKey,
        in place: String,
        among choice: [String: StageMeaning],
        passed: Set<String> = []
    ) -> InstantSet {
        .any(stays(of: key).filter { isMet(place, $0, key) }.map { stay in
            var sets = [stay.instants(), .condition(
                holds: meaning(stay, key, isNegated: false),
                fails: meaning(stay, key, isNegated: true)
            )]
            if stay.place != key.entity, case let .mover(mover) = containment.climb(from: stay.place, to: place) {
                let stages = map.stages(meant: mover, stage: nil, at: nil)
                guard
                    !passed.contains(mover),
                    let next = stages.count > 1 ? choice[mover]?.held : stages.first
                else {
                    return .none
                }
                
                sets.append(instants(of: next, in: place, among: choice, passed: passed.union([mover])))
            }
            
            return .all(sets)
        })
    }
    
    /// The point the moment names; `nil` for a time.
    private func anchor(of moment: Moment) -> TimePoint? {
        guard case let .anchor(anchor) = moment else { return nil }
        
        return .event(anchor.event, anchor.point == .start ? .start : .end)
    }
    
    /// The event's point whose node `node` is; `nil` for any other.
    private func anchor(at node: Int) -> TimePoint? {
        guard let point = table.points[node], case .event = point else { return nil }
        
        return point
    }
    
    /// Where `place` contains the chain's last place at no instant the window shares with each stay of the chain: it
    /// does where it contains `mover`, the first mover that place's climb meets. Each stay of `mover` at a place
    /// `place` may contain extends the chain, and the mover's position fails at each instant its stage holds, a rule of
    /// the book. `missed` is where the chain so far misses.
    private func chained(
        _ place: String,
        over window: StageWindow,
        through chain: [Whereabout],
        missed: TimeConstraint,
        mover: String,
        passed: Set<String> = []
    ) -> [TimeConstraint] {
        // A chain back to a mover on it is a cycle at its instants, which no history has (`cycles(at:)`).
        guard !passed.contains(mover) else { return [] }
        
        var constraints: [TimeConstraint] = []
        for key in map.stages(meant: mover, stage: nil, at: nil) {
            for stay in stays(of: key) where isMet(place, stay, key) {
                let outside = misses(window, stay)
                constraints += outside.definitions
                var apart = missed.or(meaning(stay, key, isNegated: true)).or(outside.constraint)
                for link in chain {
                    let shared = misses(window, sharedBy: link, stay)
                    constraints += shared.definitions
                    apart = apart.or(shared.constraint)
                }
                guard
                    stay.place != key.entity,
                    case let .mover(next) = containment.climb(from: stay.place, to: place)
                else {
                    constraints.append(apart)
                    continue
                }
                
                constraints += chained(
                    place,
                    over: window,
                    through: chain + [stay],
                    missed: apart,
                    mover: next,
                    passed: passed.union([mover])
                )
            }
            let rule = PositionRule { [self] node, anchor, position in
                DefinitionalForm(missed).or(missing(
                    place,
                    over: window,
                    of: key,
                    through: chain,
                    at: node,
                    anchor: anchor,
                    position: position
                ))
            }
            constraints += book.binding(key, in: choices.branch, by: rule)
        }
        
        return constraints
    }
    
    /// Where `located` holds in the stage at the reader's instant: a stay at a place `place` contains holds it, or the
    /// position places the stage (`placed(_:in:within:isNegated:)`) and is there. By the links alone, the first.
    private func holding(
        _ key: StageKey,
        place: String,
        at position: Int?,
        within reader: ContainmentReader
    ) -> TimeConstraint {
        let node = reader.node
        var present = TimeConstraint.never
        for stay in stays(of: key) {
            switch fixed(place, stay, key, within: reader) {
            case true?:
                present = present.or(meaning(stay, key, isNegated: false).and(stay.inside(node)))
                
            case false?:
                break
                
            case nil:
                present = present.or(putting(stay, key, in: place, within: reader, isNegated: false))
            }
        }
        guard reader.readsPositions else { return present }
        
        let placed = placed(key, in: place, within: reader, isNegated: false)
        let positioned = positioned(key, at: position, in: place, within: reader, isNegated: false)
        
        return present.or(placed.and(positioned))
    }
    
    /// Where `located` fails in the stage at the reader's instant: no stay at a place `place` contains holds it, and
    /// the position does not place the stage (`placed(_:in:within:isNegated:)`) or is not there. By the links alone,
    /// the first.
    private func failing(
        _ key: StageKey,
        place: String,
        at position: Int?,
        within reader: ContainmentReader
    ) -> TimeConstraint {
        var absent = TimeConstraint.always
        for stay in stays(of: key) {
            switch fixed(place, stay, key, within: reader) {
            case true?:
                absent = absent.and(holds(stay, key, within: reader, isNegated: true))
                
            case false?:
                break
                
            case nil:
                absent = absent.and(putting(stay, key, in: place, within: reader, isNegated: true))
            }
        }
        guard reader.readsPositions else { return absent }
        
        let unplaced = placed(key, in: place, within: reader, isNegated: true)
        let positioned = positioned(key, at: position, in: place, within: reader, isNegated: true)
        
        return absent.and(unplaced.or(positioned))
    }
    
    /// Where the stage's position places it at the reader's instant, which the stage holds, for `located` at `place`:
    /// no stay whose place `place` may not contain rules it out (`refuting`), as none does by the links alone, and the
    /// part no place decides holds
    /// (`placed(_:at:isNegated:)`), of a mover through a truth node, so that it is one alternative. Negated, where one
    /// rules it out or that part fails.
    private func placed(
        _ key: StageKey,
        in place: String,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        let isMover = containment.movers.contains(key.entity)
        var result = isNegated ? TimeConstraint.never : .always
        // A place's stay at itself is no trip's end: it says that the place lies in no other.
        for stay in stays(of: key) where reader.basis == .located && stay.place != key.entity {
            let isFixed = fixed(place, stay, key, within: reader)
            guard isFixed != true else { continue }
            
            let condition: TimeConstraint
            if isFixed == nil || isMover {
                condition = refuting(stay, key, place: place, within: reader, isNegated: !isNegated)
            } else if isNegated {
                condition = meaning(stay, key, isNegated: false).and(nearing(stay, key, to: place, within: reader))
            } else {
                condition = meaning(stay, key, isNegated: true).or(clearing(stay, key, to: place, within: reader))
            }
            result = isNegated ? result.or(condition) : result.and(condition)
        }
        let free = placed(key, at: reader.node, isNegated: isNegated)
        if isNegated {
            return result.or(free)
        }
        
        return result.and(isMover ? reader.definitions.truth(of: free) : free)
    }
    
    /// Where each stay of the stage of a loose place rules `located` out at `place`, or, negated, does not
    /// (`refuting`), each through a truth node every loose place reads whose stay is the same, but for one that holds a
    /// place of a route, which goes along with it. None where no route may lead on a trip, as where the place its
    /// `within` names does not exist, no stay holds the instant.
    private func refuted(
        _ key: StageKey,
        in place: String,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> [TimeConstraint] {
        let ends = travel.routes.filter { $0.holds(in: travel.branch) }.flatMap(\.places)
        guard !ends.isEmpty else { return [] }
        
        let holdsEnd = ends.contains { end in
            containment.climb(from: end, to: key.entity).isMet
        }
        
        return stays(of: key).filter { fixed(place, $0, key, within: reader) != true }.map { stay in
            let name = ["refuted", isNegated ? "failing" : "holding", stay.place, place, String(reader.node)]
                + [stay.from, stay.to].map { $0.map(String.init) ?? "" } + [holdsEnd ? key.entity : ""]
            
            return reader.definitions.truth(named: name, isGrounded: isNegated) { [self] in
                refuting(stay, key, place: place, within: reader, isNegated: isNegated)
            }
        }
    }
    
    /// Where the stage's position places it at the instant `node`, which the stage holds, the part no place decides: no
    /// lasting stay of the stage holds the instant, as while one does the place lies at the stay's place. Negated,
    /// where one does.
    private func placed(_ key: StageKey, at node: Int, isNegated: Bool) -> TimeConstraint {
        var result = isNegated ? TimeConstraint.never : .always
        for stay in stays(of: key) where stay.isLasting {
            result = isNegated
                ? result.or(meaning(stay, key, isNegated: false).and(stay.inside(node)))
                : result.and(meaning(stay, key, isNegated: true).or(stay.outside(node)))
        }
        
        return result
    }
    
    /// Where the stay is of the stage and holds the reader's instant; negated, where it is not or does not. A stay of a
    /// mover is read through a truth node, so that "no such stay holds the instant" is one alternative.
    private func holds(
        _ stay: Whereabout,
        _ key: StageKey,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        guard containment.movers.contains(key.entity) else {
            return isNegated
                ? meaning(stay, key, isNegated: true).or(stay.outside(reader.node))
                : meaning(stay, key, isNegated: false).and(stay.inside(reader.node))
        }
        
        let held = isNegated
            ? meaning(stay, key, isNegated: true).or(stay.outside(reader.node))
            : meaning(stay, key, isNegated: false).and(stay.inside(reader.node))
        
        return reader.definitions.truth(of: held)
    }
    
    /// Where the stay, at a place that may move, is of the stage, holds the reader's instant, and `place` contains its
    /// place there; negated, where one of those fails. Read through a truth node.
    private func putting(
        _ stay: Whereabout,
        _ key: StageKey,
        in place: String,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        let node = reader.node
        let put = isNegated
            ? meaning(stay, key, isNegated: true).or(stay.outside(node)).or(reader.failing(place, stay.place))
            : meaning(stay, key, isNegated: false).and(stay.inside(node)).and(reader.holding(place, stay.place))
        
        return reader.definitions.truth(of: put)
    }
    
    /// Where the stay rules `located` out at the reader's instant: it is of the stage, `place` does not contain its
    /// place there, the instant is nearer to it than the travel time, and no explained move lies between; negated,
    /// where one of those fails. Read through a truth node.
    private func refuting(
        _ stay: Whereabout,
        _ key: StageKey,
        place: String,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        let isMoving = fixed(place, stay, key, within: reader) == nil
        var refuted = meaning(stay, key, isNegated: isNegated)
        if isNegated {
            refuted = isMoving ? refuted.or(reader.holding(place, stay.place)) : refuted
            refuted = refuted.or(clearing(stay, key, to: place, within: reader))
        } else {
            refuted = isMoving ? refuted.and(reader.failing(place, stay.place)) : refuted
            refuted = refuted.and(nearing(stay, key, to: place, within: reader))
        }
        
        return reader.definitions.truth(of: refuted)
    }
    
    /// Where the reader's instant is nearer to the stay than the travel time to `place`, with no explained move of the
    /// stage between.
    private func nearing(_ stay: Whereabout, _ key: StageKey, to place: String, within reader: ContainmentReader)
        -> TimeConstraint {
        nearness(of: stay, key, to: place, within: reader, means: located(stay, key, at: reader.node), isNegated: false)
            .and(crossing(stay, key, at: reader.node, isNegated: true))
    }
    
    /// Where the reader's instant is not nearer to the stay than the travel time to `place`, or an explained move of
    /// the stage lies between.
    private func clearing(_ stay: Whereabout, _ key: StageKey, to place: String, within reader: ContainmentReader)
        -> TimeConstraint {
        nearness(of: stay, key, to: place, within: reader, means: located(stay, key, at: reader.node), isNegated: true)
            .or(crossing(stay, key, at: reader.node, isNegated: false))
    }
    
    /// The means of a trip from the instant at `node` to the stay as `located` reads it, among the stage's other stays.
    private func located(_ stay: Whereabout, _ key: StageKey, at node: Int) -> TripMeans {
        means(of: stay, after: node, among: stays(of: key).filter { $0 != stay }, key)
    }
    
    /// The means of a trip from the instant at `end` to the stay `later`: its `means` where no stay among `others` lies
    /// between the two.
    private func means(
        of later: Whereabout,
        after end: Int,
        among others: [Whereabout],
        _ key: StageKey
    ) -> TripMeans {
        guard let means = later.means, let start = later.from else { return .none }
        
        return .given(
            means,
            has: lying(between: (end: end, start: start), among: others, key, isNegated: true),
            lacks: lying(between: (end: end, start: start), among: others, key, isNegated: false)
        )
    }
    
    /// Whether `place` may contain the stay's place in some history: a place's lasting stay at itself is in no other.
    private func isMet(_ place: String, _ stay: Whereabout, _ key: StageKey) -> Bool {
        guard stay.place != key.entity else { return place == stay.place }
        
        return containment.climb(from: stay.place, to: place).isMet
    }
    
    /// Whether `place` contains the stay's place at each instant of the stay in every history, or in none; `nil` where
    /// that may differ. A place's lasting stay at itself is in no place but itself.
    private func fixed(
        _ place: String,
        _ stay: Whereabout,
        _ key: StageKey,
        within reader: ContainmentReader
    ) -> Bool? {
        guard stay.place != key.entity else { return place == stay.place }
        guard let fixed = reader.fixed(place, stay.place) else {
            return isStill(over: stay) ? containment.contains(place, stay.place) : nil
        }
        
        return fixed
    }
    
    /// Where the stage's position `position` is a place `place` contains at the reader's instant, or is not. A mover's
    /// position is never inside itself, and a mover that is never moved has none, as a lasting stay always holds it.
    private func positioned(
        _ key: StageKey,
        at position: Int?,
        in place: String,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        guard let position else { return .never }
        
        let excluded = containment.movers.contains(key.entity) ? key.entity : nil
        
        let positioned = reader.position(
            position,
            of: key.entity,
            in: place,
            excluding: excluded,
            isNegated: isNegated
        )
        guard !isNegated, !stays.isEntered(place) else { return positioned }
        
        // Each way up to it ends where it exists. Said here, a place that is gone needs no way to be tried.
        return positioned.and(existing(place, at: reader.node))
    }
    
    /// Where `located` of the stage at `place` fails at `position` at the instant `node`, the point of `anchor` where
    /// it is one, or the window misses the instant, or, through the stays of `chain`, which lead from the stage read to
    /// this mover, the stage does not hold it or one of them misses it. With the definitions of the nodes it reads.
    private func missing(
        _ place: String,
        over window: StageWindow,
        of key: StageKey,
        through chain: [Whereabout],
        at node: Int,
        anchor: TimePoint?,
        position: Int
    ) -> DefinitionalForm {
        let instant = StayInterval(from: node, ending: StayEnding(node: node, atoms: []))
        let missed = window.misses(instant, reader: self.reader)
        var outside = missed.constraint
        if !chain.isEmpty {
            outside = outside.or(TimeConstraint(map.holding(key, from: node, to: node)).negation())
        }
        for link in chain {
            outside = outside.or(link.outside(node))
        }
        let reader = reader(at: node, anchor: anchor)
        reader.place(position, of: key, allowed: .always)
        let met = outside.or(failing(key, place: place, at: position, within: reader))
        
        return DefinitionalForm(met, definitions: missed.definitions + reader.definitions.constraints)
    }
    
    /// That the rank `rank` lies below the rank of `outer` at the instant `node`, or, not strict, at most at it, or
    /// that `other` holds: a definition of the two ranks (`TimeConstraint.defined`), as no history reads them.
    private func ranking(
        _ rank: Int,
        below outer: String,
        at node: Int,
        isStrict: Bool,
        or other: TimeConstraint
    ) -> TimeConstraint {
        // It reads neither rank then, so it defines none.
        guard !other.isAlways else { return .always }
        
        let outerRank = book.rank(of: outer, at: node, in: choices.branch).node
        let below = TimeFormula.atom(.difference(from: outerRank, to: rank, most: Bound(0, isStrict: isStrict)))
        
        return TimeConstraint(formula: .any([below, other.formula]), defined: [rank, outerRank])
    }
    
    /// A reader of containment at `node`, the point of `anchor` where it is one.
    private func reader(at node: Int, anchor: TimePoint?) -> ContainmentReader {
        ContainmentReader(
            node: node,
            whereabouts: self,
            containment: containment,
            anchor: anchor,
            definitions: TruthDefinitions(table: table)
        )
    }
    
    /// Where an explained move of the stage lies between the stay and `node`: the stay is before the move and `node` no
    /// earlier than its end, or the stay is after it and `node` no later than its start. Negated, where none does.
    private func crossing(_ stay: Whereabout, _ key: StageKey, at node: Int, isNegated: Bool) -> TimeConstraint {
        var result = isNegated ? TimeConstraint.always : .never
        for move in stays(of: key) where move.isExplained {
            guard let event = move.event else { continue }
            
            let start = table.node(.event(event, .start))
            let end = table.node(.event(event, .end))
            let side = side(of: stay, around: move, at: event)
            let later = TimeConstraint([.difference(from: node, to: end, most: Bound(0))])
            let earlier = TimeConstraint([.difference(from: start, to: node, most: Bound(0))])
            let crossed = side.before.and(later).or(side.after.and(earlier))
            result = isNegated
                ? result.and(meaning(move, key, isNegated: true).or(crossed.negation()))
                : result.or(meaning(move, key, isNegated: false).and(crossed))
        }
        
        return result
    }
    
    /// Where an explained move of the stage lies between the two stays: one is before it and the other after it.
    /// Negated, where none does.
    private func crossing(
        _ pair: (first: Whereabout, second: Whereabout),
        _ key: StageKey,
        isNegated: Bool
    ) -> TimeConstraint {
        var result = isNegated ? TimeConstraint.always : .never
        for move in stays(of: key) where move.isExplained {
            guard let event = move.event else { continue }
            
            let first = side(of: pair.first, around: move, at: event)
            let second = side(of: pair.second, around: move, at: event)
            let crossed = first.before.and(second.after).or(second.before.and(first.after))
            result = isNegated
                ? result.and(meaning(move, key, isNegated: true).or(crossed.negation()))
                : result.or(meaning(move, key, isNegated: false).and(crossed))
        }
        
        return result
    }
    
    /// Where the stay is before the explained move of the event, and where it is after it: before as a participant of
    /// the event or where it ends by the event's start, after as the stay the move gives or where it starts from the
    /// event's end.
    private func side(
        of stay: Whereabout,
        around move: Whereabout,
        at event: String
    ) -> (before: TimeConstraint, after: TimeConstraint) {
        let isOwn = stay.event == move.event && stay.isLocation
        let isParticipant = stay.event == move.event && !stay.isLocation
        let before = isOwn ? .never : isParticipant ? .always : stay.ended(by: table.node(.event(event, .start)))
        let after = isOwn ? .always : stay.started(from: table.node(.event(event, .end)))
        
        return (before: before, after: after)
    }
    
    /// The lasting stay ends where one of the moves that may end it begins to run from the stay's own start on, at the
    /// move's start or, where the move runs already, at its own; at one of `stops`; or past every instant. And it ends
    /// at or before each of them. A move that ends as the stay starts may end it only where it follows the stay's own
    /// event, beginning as that ends after some time, and always where no event gives the stay.
    private func ends(
        of stay: Whereabout,
        at ending: StayEnding,
        by moves: [EventReference],
        _ stops: [Int],
        _ key: StageKey
    ) -> [TimeConstraint] {
        func lies(at node: Int) -> TimeConstraint {
            TimeConstraint(ending.atoms + [
                .difference(from: node, to: ending.node, most: Bound(0)),
                .difference(from: ending.node, to: node, most: Bound(0))
            ])
        }
        func isBounded(by node: Int) -> TimeConstraint {
            TimeConstraint(ending.atoms + [.difference(from: node, to: ending.node, most: Bound(0))])
        }
        var earliest = stay.isCut.map { ChoiceTable.truth(of: $0, isNegated: true) } ?? .never
        var constraints: [TimeConstraint] = []
        for move in moves {
            let start = table.node(.event(move.event, .start))
            let meant = stageReader.meaning(key, by: move, isHeld: true, isNegated: false)
            let unmeant = stageReader.meaning(key, by: move, isHeld: true, isNegated: true)
            guard let own = stay.start else {
                earliest = earliest.or(lies(at: start).and(meant))
                constraints.append(unmeant.or(isBounded(by: start)))
                continue
            }
            
            let end = table.node(.event(move.event, .end))
            let isAfter = TimeConstraint([.difference(from: start, to: own, most: Bound(0))])
            var mayEnd = TimeConstraint.always
            if let giver = stay.event.map({ table.node(.event($0, .start)) }) {
                let hasLength = TimeConstraint([.difference(from: own, to: giver, most: Bound(0, isStrict: true))])
                mayEnd = TimeConstraint([.difference(from: end, to: own, most: Bound(0, isStrict: true))])
                    .or(isAfter.and(hasLength))
            }
            let begun = lies(at: start).and(isAfter).or(lies(at: own).and(isAfter.negation()))
            earliest = earliest.or(begun.and(mayEnd).and(meant))
            constraints.append(unmeant.or(mayEnd.negation()).or(isBounded(by: start)).or(isBounded(by: own)))
        }
        for stop in stops {
            let lying = map.lying(stop)
            earliest = earliest.or(lies(at: stop).and(lying))
            constraints.append(lying.negation().or(isBounded(by: stop)))
        }
        
        return [earliest] + constraints
    }
    
    /// The references of the `location` effects that may move the stage of a place, each once.
    private func moves(of key: StageKey) -> [EventReference] {
        var moves: [EventReference] = []
        for stay in stays(of: key) where stay.isLasting {
            if let reference = stay.reference, !moves.contains(reference) {
                moves.append(reference)
            }
        }
        
        return moves
    }
    
    private func stays(of key: StageKey) -> [Whereabout] {
        stays.whereabouts(of: key, in: map)
    }
    
    /// Where the stay is of the stage (`StageTimeReader.meaning(_:of:isNegated:)`).
    private func meaning(_ stay: Whereabout, _ key: StageKey, isNegated: Bool) -> TimeConstraint {
        stageReader.meaning(stay, of: key, isNegated: isNegated)
    }
    
    /// Where no instant of the window lies in the stay.
    private func misses(_ window: StageWindow, _ stay: Whereabout) -> DefinitionalForm {
        window.misses(stay.interval, reader: reader)
    }
    
    /// Where the two stays are apart, or no instant of the window lies from the start of one to the end of the other.
    /// The instants the stays of a chain share, from the latest start to the earliest end, are one such stretch and lie
    /// in each, so the window misses them exactly where it misses one. A window of one interval need only miss a stay,
    /// or two stays be apart (one-dimensional Helly).
    private func misses(
        _ window: StageWindow,
        sharedBy first: Whereabout,
        _ second: Whereabout
    ) -> DefinitionalForm {
        let apart = DefinitionalForm(first.interval.misses(second.interval))
        guard !window.isInterval else { return apart }
        
        return [(first, second), (second, first)].reduce(apart) { result, stays in
            let stretch = StayInterval(from: stays.0.interval.from, ending: stays.1.interval.ending)
            
            return result.or(window.misses(stretch, reader: reader))
        }
    }
    
    /// Where `node` lies nearer to the stay than the travel time between its place and `place`, a trip from `node` to
    /// the stay having `means`, one from the instant it starts at too; negated, where it does not. One alternative
    /// inside the stay, and on each side of it one for each way the routes' periods and the means may stand.
    /// Where the travel times the trip may have give more than one reach, the instants between the least and the
    /// greatest are `unknown`. `unknown` where the routes are too many or their numbers leave `Int`'s range.
    private func nearness(
        of stay: Whereabout,
        _ key: StageKey,
        to place: String,
        within reader: ContainmentReader,
        means: TripMeans,
        isNegated: Bool
    ) -> TimeConstraint {
        let instants = [reader.node, stay.from, stay.to].compactMap { $0 }
        guard isStill(stay.place, place, for: key.entity, at: instants) else {
            return nearness(moving: stay, key, to: place, within: reader, means: means, isNegated: isNegated)
        }
        guard !travel.isNested(stay.place, place) else { return isNegated ? .always : .never }
        
        let node = reader.node
        
        let leading = travel.leading(stay.place, place) { isStill($0, at: instants) }
        let fixed = leading.filter { travel.routes[$0.index].period == nil }
        let periodic = leading.filter { travel.routes[$0.index].period != nil }
        let limits = ResourceLimits.current
        guard limits.allows(periodic.count, within: .periodicRoutes) else { return .unknown }
        
        var result = TimeConstraint.never
        // Inside the stay the trip holds no instant, so it may take no route with a period, and no trip lies on
        // either side of the instant, so it has no means.
        let within = self.inside(stay, at: node, reachedBy: means)
        let inside = travel.reach(of: travel.time(between: stay.place, and: place, taking: fixed, means: nil))
        if inside.isSatisfiable != isNegated {
            result = result.or(within)
        }
        var sides: [TripSide] = []
        if let ending = stay.ending {
            sides.append(TripSide(leave: ending.node, arrive: node, means: .none, atoms: ending.atoms))
        }
        if let from = stay.from {
            sides.append(TripSide(leave: node, arrive: from, means: means, atoms: []))
        }
        for side in sides {
            let after = apart(on: side)
            for way in tripRoutes(periodic, leave: side.leave, arrive: side.arrive) {
                let routes = TripRoutes(
                    condition: way.condition,
                    taken: fixed + way.taken,
                    undecided: way.undecided
                )
                for (condition, byMeans) in side.means.ways {
                    let bounds = reach(stay.place, place, routes: routes, means: byMeans)
                    let exact = isNegated ? bounds.strongest : bounds.weakest
                    let surely = distance(from: side.leave, to: side.arrive, within: exact, isNegated: isNegated)
                    let held = condition.and(way.condition)
                    result = result.or(held.and(TimeConstraint(side.atoms + [after] + surely)))
                    if bounds.weakest != bounds.strongest {
                        let loose = isNegated ? bounds.weakest : bounds.strongest
                        let gap = distance(from: side.leave, to: side.arrive, within: loose, isNegated: isNegated)
                        result = result.or(held.and(TimeConstraint(side.atoms + [after] + gap + [.unknown])))
                    }
                }
            }
        }
        
        return result
    }
    
    /// Where the stay holds `node`, but for its start where a trip to it from there may have a means.
    private func inside(_ stay: Whereabout, at node: Int, reachedBy means: TripMeans) -> TimeConstraint {
        guard means.named != nil, let from = stay.from else { return stay.inside(node) }
        
        let past = TimeAtom.difference(from: node, to: from, most: Bound(0, isStrict: true))
        
        return stay.inside(node).and(TimeConstraint([past]))
    }
    
    /// That the side's trip lies apart from the inside of the stay: it leaves before it arrives, or, where it may have
    /// a means, no later.
    private func apart(on side: TripSide) -> TimeAtom {
        .difference(from: side.arrive, to: side.leave, most: Bound(0, isStrict: side.means.named == nil))
    }
    
    /// Whether neither place moves nor holds, in some history, a place of a route that moves, but one that goes along
    /// with `leaver`, so the routes that lead on a trip between the two are the same at each of `instants`.
    private func isStill(_ place: String, _ other: String, for leaver: String, at instants: [Int]) -> Bool {
        guard isStill(place, at: instants), isStill(other, at: instants) else { return false }
        
        return travel.movingEnds.allSatisfy { end in
            guard !containment.goesAlong(end, with: leaver), !isStill(end, at: instants) else { return true }
            
            return containment.possibleContainers(of: end).allSatisfy { $0 != place && $0 != other }
        }
    }
    
    /// Whether the place lies where its `within` chain puts it at each of `instants` in every history: no mover is on
    /// the chain, or ones alone that are where their `within` puts them while they and that place exist, as both surely
    /// do then.
    private func isStill(_ place: String, at instants: [Int]) -> Bool {
        guard case let .mover(mover) = containment.climb(from: place, to: nil) else { return true }
        guard
            containment.isWithinParent(mover),
            let parent = containment.parent(of: mover)
        else {
            return false
        }
        
        return [mover, parent].allSatisfy { held in instants.allSatisfy { existing(held, at: $0).isAlways } }
            && isStill(parent, at: instants)
    }
    
    /// Where one stage of the place exists from `start` to `end`.
    private func existing(_ place: String, from start: Int, to end: Int) -> TimeConstraint {
        guard !stageReader.isTimeless(place) else { return .always }
        
        let held = stageReader.held(place, from: start, to: end)
        let isSure = settled.isSure(place, from: start, to: end, in: map.branch, where: map.reading(held))
        
        return isSure ? .always : held
    }
    
    /// Whether the stay's place lies where its `within` chain puts it at each instant of the stay in every history, as
    /// `isStill(_:at:)`: one stage of each place on the chain is there from the stay's start to its end.
    private func isStill(over stay: Whereabout) -> Bool {
        guard let from = stay.from, let to = stay.to, stay.isCut == nil else { return false }
        guard isStill(stay.place, at: [from, to]) else { return false }
        
        return ([stay.place] + containment.containers(of: stay.place)).allSatisfy { place in
            existing(place, from: from, to: to).isAlways
        }
    }
    
    /// `nearness` where the stay's place, `place` or a place of a route in either may move. Each side's trip is read
    /// where it is: the place it leaves at the instant it leaves and the place it arrives at at the instant it arrives,
    /// the stay's end or start through a reader there. It is near where neither place contains the other at either and
    /// `node` is within the reach of the routes (`reaching`). Inside the stay both are read at `node`, where the trip
    /// holds no instant; its means' routes count at the stay's start and before it, where it has one.
    private func nearness(
        moving stay: Whereabout,
        _ key: StageKey,
        to place: String,
        within reader: ContainmentReader,
        means: TripMeans,
        isNegated: Bool
    ) -> TimeConstraint {
        let node = reader.node
        let standing = standing(stay.place, place, key, within: reader, isNegated: isNegated)
        // The start of the stay belongs to the trip to it, which may have a means.
        let arriving = arriving(stay.place, place, key, within: reader, by: means, isNegated: isNegated)
        var result = TimeConstraint.never
        if isNegated {
            result = inside(stay, at: node, reachedBy: means).and(standing)
        } else if let from = stay.from {
            let past = TimeAtom.difference(from: node, to: from, most: Bound(0, isStrict: true))
            result = stay.inside(node).and(standing).and(TimeConstraint([past]).or(arriving))
        } else {
            result = stay.inside(node).and(standing)
        }
        
        if let ending = stay.ending {
            let side = TripSide(leave: ending.node, arrive: node, means: .none, atoms: ending.atoms)
            result = result.or(siding(side, stay.place, place, key, within: reader, isNegated: isNegated))
        }
        guard let from = stay.from else { return result }
        
        let side = TripSide(leave: node, arrive: from, means: means, atoms: [])
        let sided = siding(side, stay.place, place, key, within: reader, isNegated: isNegated)
        guard isNegated, means.named != nil else { return result.or(sided) }
        
        // At the start itself the routes leave it far only where the travel time is 0, and not where there is none.
        let before = TimeAtom.difference(from: from, to: node, most: Bound(0, isStrict: true))
        
        return result.or(sided.and(TimeConstraint([before]).or(standing).or(arriving)))
    }
    
    /// Where a trip without a means between the two places, that leaves and arrives at the reader's instant, takes
    /// time or has no travel time: neither contains the other, and no general route makes it 0 (`stopping`). Negated,
    /// where its travel time is 0.
    private func standing(
        _ stayPlace: String,
        _ place: String,
        _ key: StageKey,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        let trip = (stay: reader, place: reader)
        let stopped = stopping(nil, stayPlace, place, key, within: reader, isNegated: !isNegated)
        
        return isNegated
            ? nesting(stayPlace, place, on: trip).or(stopped)
            : apart(stayPlace, place, on: trip).and(stopped)
    }
    
    /// Where no route with the means the trip has makes the travel time of its kind 0 at the reader's instant, or it
    /// has none; negated, where it has one and a route with it does.
    private func arriving(
        _ stayPlace: String,
        _ place: String,
        _ key: StageKey,
        within reader: ContainmentReader,
        by means: TripMeans,
        isNegated: Bool
    ) -> TimeConstraint {
        guard let named = means.named, let condition = means.condition else { return isNegated ? .never : .always }
        
        let stopped = stopping(named, stayPlace, place, key, within: reader, isNegated: !isNegated)
        
        return isNegated ? condition.has.and(stopped) : condition.lacks.or(stopped)
    }
    
    /// Where a route of the kind, the general ones or those with one means, takes no time and leads on a trip between
    /// the two places that leaves and arrives at the reader's instant, so takes no route with a period; negated, where
    /// none does.
    private func stopping(
        _ kind: CodePointString?,
        _ stayPlace: String,
        _ place: String,
        _ key: StageKey,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        let trip = (stay: reader, place: reader)
        var result = isNegated ? TimeConstraint.always : .never
        for index in travel.routes.indices {
            let route = travel.routes[index]
            guard
                route.holds(in: travel.branch), route.means == kind, route.period == nil,
                travel.takesNoTime(index)
            else {
                continue
            }
            
            let joins = joining(index, of: key, stayPlace, place, on: trip, isBounding: false, isNegated: isNegated)
            result = isNegated ? result.and(joins) : result.or(joins)
        }
        
        return result
    }
    
    /// Where the reader's instant is on the side of the stay and neither place contains the other at either end of the
    /// side's trip, and within the reach of the routes the trip may take (`reaching`); negated, where it is on the side
    /// and one contains the other or it is out of their reach.
    private func siding(
        _ side: TripSide,
        _ stayPlace: String,
        _ place: String,
        _ key: StageKey,
        within reader: ContainmentReader,
        isNegated: Bool
    ) -> TimeConstraint {
        let node = reader.node
        let routes = travel.routes.indices.filter { travel.routes[$0].holds(in: travel.branch) }
        let trip = (stay: reader.reading(at: side.leave == node ? side.arrive : side.leave), place: reader)
        let after = TimeConstraint([apart(on: side)] + side.atoms)
        let general = reaching(
            routes.filter { travel.routes[$0].means == nil },
            of: key,
            stayPlace,
            place,
            on: trip,
            side,
            isNegated: isNegated
        )
        var near = general
        if let means = side.means.named, let condition = side.means.condition {
            // With a means the travel time is the greater of the two kinds', so either kind's reach is near.
            let kind = routes.filter { travel.routes[$0].means == means }
            let byKind = reaching(kind, of: key, stayPlace, place, on: trip, side, isNegated: isNegated)
            near = isNegated ? near.and(condition.lacks.or(byKind)) : near.or(condition.has.and(byKind))
        }
        // Where the routes alone decide the side, where its places lie is not read.
        if isNegated {
            return near.isAlways ? after : after.and(nesting(stayPlace, place, on: trip).or(near))
        }
        
        return near.isNever ? .never : after.and(apart(stayPlace, place, on: trip)).and(near)
    }
    
    /// Where `arrive` lies within the reach of a route of `kind` the trip may take that bounds it, and of each that
    /// leads on it; negated, where it lies beyond that of each that bounds it, or of one that leads on it.
    private func reaching(
        _ kind: [Int],
        of key: StageKey,
        _ stayPlace: String,
        _ place: String,
        on trip: (stay: ContainmentReader, place: ContainmentReader),
        _ side: TripSide,
        isNegated: Bool
    ) -> TimeConstraint {
        func joined(_ index: Int, isBounding: Bool, isNegated: Bool) -> TimeConstraint {
            let joins = joining(
                index,
                of: key,
                stayPlace,
                place,
                on: trip,
                isBounding: isBounding,
                isNegated: isNegated
            )
            let missed = isNegated ? joins.isAlways : joins.isNever
            guard !missed else { return joins }
            
            let takes = taking(index, side, isNegated: isNegated)
            
            return isNegated ? joins.or(takes) : joins.and(takes)
        }
        func near(_ index: Int) -> TimeConstraint {
            TimeConstraint(distance(
                from: side.leave,
                to: side.arrive,
                within: reach(ofRoute: index),
                isNegated: isNegated
            ))
        }
        let bounds = kind.map { joined($0, isBounding: true, isNegated: isNegated) }
        // With no route that may bound the trip, those that lead on it are not read.
        guard bounds.contains(where: { isNegated ? !$0.isAlways : !$0.isNever }) else {
            return isNegated ? .always : .never
        }
        
        var any = TimeConstraint.never
        var every = TimeConstraint.always
        // One that takes no time has no reach, and one that bounds the trip in every history is read as one that leads.
        for (index, bound) in zip(kind, bounds) where !travel.takesNoTime(index) {
            if isNegated {
                every = every.and(bound.isNever ? bound : bound.or(near(index)))
            } else {
                any = any.or(bound.isAlways ? bound : bound.and(near(index)))
            }
        }
        for index in leading(kind, bounds, isNegated: isNegated) {
            if isNegated {
                any = any.or(joined(index, isBounding: false, isNegated: false).and(near(index)))
            } else {
                every = every.and(joined(index, isBounding: false, isNegated: true).or(near(index)))
            }
        }
        
        return isNegated ? every.or(any) : any.and(every)
    }
    
    /// The routes of `kind` that may set its least time: those as fast as each that bounds the trip in every history.
    /// `bounds` gives where each does, or, when negated, where it does not.
    private func leading(_ kind: [Int], _ bounds: [TimeConstraint], isNegated: Bool) -> [Int] {
        let sure = zip(kind, bounds).filter { isNegated ? $1.isNever : $1.isAlways }.map { $0.0 }
        
        return kind.filter { index in
            sure.allSatisfy { !travel.isBelow(travel.least(ofRoute: $0), travel.least(ofRoute: index)) }
        }
    }
    
    /// Where the route leads on the trip: one of its places contains the stay's place where the trip reads it, or lies
    /// in it there by the stays, and the other `place` alike; given `isBounding`, where it bounds the trip
    /// (`TripRoute`), of one that takes time where both places are put in its own (`ContainmentBasis.put`). Negated,
    /// where it does not.
    private func joining(
        _ index: Int,
        of key: StageKey,
        _ stayPlace: String,
        _ place: String,
        on trip: (stay: ContainmentReader, place: ContainmentReader),
        isBounding: Bool,
        isNegated: Bool
    ) -> TimeConstraint {
        let missed = isNegated ? TimeConstraint.always : .never
        func meeting(_ end: String, _ other: String, on reader: ContainmentReader) -> TimeConstraint {
            let isServing = isBounding && !travel.takesNoTime(index)
            let read = isServing ? reader.reading(by: .put) : reader
            let holds = isNegated ? read.failing(end, other) : read.holding(end, other)
            guard !isServing else { return holds }
            guard isNegated ? !holds.isNever : !holds.isAlways else { return holds }
            
            let links = reader.reading(by: .stayed(leaver: key.entity))
            
            return isNegated ? holds.and(links.failing(other, end)) : holds.or(links.holding(other, end))
        }
        func joining(_ left: String, _ reached: String) -> TimeConstraint {
            let stays = meeting(left, stayPlace, on: trip.stay)
            guard stays != missed else { return missed }
            
            let places = meeting(reached, place, on: trip.place)
            
            return isNegated ? stays.or(places) : stays.and(places)
        }
        let ends = travel.routes[index].places
        let forth = joining(ends[0], ends[1])
        let back = joining(ends[1], ends[0])
        
        return isNegated ? forth.and(back) : forth.or(back)
    }
    
    /// Where the trip may take the route: its `period` allows an instant after the trip leaves and before it arrives;
    /// negated, where it allows none, or `unknown` where that is not read.
    private func taking(_ index: Int, _ side: TripSide, isNegated: Bool) -> TimeConstraint {
        guard let period = travel.routes[index].period else { return isNegated ? .never : .always }
        guard let read = reading(period, after: side.leave, before: side.arrive) else {
            return isNegated ? .unknown : TimeConstraint(allowing(period, after: side.leave, before: side.arrive))
        }
        
        return isNegated ? read.barring : read.allowing
    }
    
    /// Where some route of `routes` leads on the trip between the two places, or, given `isBounding`, bounds it, and
    /// the trip may take it; negated, where none does.
    private func led(
        by routes: [Int],
        of key: StageKey,
        _ places: (String, String),
        on trip: (stay: ContainmentReader, place: ContainmentReader),
        _ side: TripSide,
        isBounding: Bool,
        isNegated: Bool
    ) -> TimeConstraint {
        var result = isNegated ? TimeConstraint.always : .never
        for index in routes {
            let joins = joining(
                index,
                of: key,
                places.0,
                places.1,
                on: trip,
                isBounding: isBounding,
                isNegated: isNegated
            )
            let takes = taking(index, side, isNegated: isNegated)
            result = isNegated ? result.and(joins.or(takes)) : result.or(joins.and(takes))
        }
        
        return result
    }
    
    /// Where another stay of the stage among `others` lies between two stays, the earlier ending at `between.end` and
    /// the later starting at `between.start`: it starts no earlier than the one and ends no later than the other.
    /// Negated, where none does.
    private func lying(
        between: (end: Int, start: Int),
        among others: [Whereabout],
        _ key: StageKey,
        isNegated: Bool
    ) -> TimeConstraint {
        var result = isNegated ? TimeConstraint.always : .never
        for other in others {
            let inside = other.started(from: between.end).and(other.ended(by: between.start))
            result = isNegated
                ? result.and(meaning(other, key, isNegated: true).or(inside.negation()))
                : result.or(meaning(other, key, isNegated: false).and(inside))
        }
        
        return result
    }
    
    /// Where one of the two places contains the other at either instant the trip reads, so its travel time is 0.
    private func nesting(
        _ stayPlace: String,
        _ place: String,
        on trip: (stay: ContainmentReader, place: ContainmentReader)
    ) -> TimeConstraint {
        let readers = trip.stay.node == trip.place.node ? [trip.place] : [trip.stay, trip.place]
        
        return readers.reduce(TimeConstraint.never) { result, reader in
            result.or(reader.holding(stayPlace, place)).or(reader.holding(place, stayPlace))
        }
    }
    
    /// Where neither of the two places contains the other at either instant the trip reads.
    private func apart(
        _ stayPlace: String,
        _ place: String,
        on trip: (stay: ContainmentReader, place: ContainmentReader)
    ) -> TimeConstraint {
        let readers = trip.stay.node == trip.place.node ? [trip.place] : [trip.stay, trip.place]
        
        return readers.reduce(TimeConstraint.always) { result, reader in
            result.and(reader.failing(stayPlace, place)).and(reader.failing(place, stayPlace))
        }
    }
    
    /// The distance up to which an instant is nearer than the route's least travel.
    private func reach(ofRoute index: Int) -> Bound {
        travel.reach(of: travel.least(ofRoute: index))
    }
    
    /// `arrive` lies within `reach` of `leave`; negated, beyond it.
    private func distance(from leave: Int, to arrive: Int, within reach: Bound, isNegated: Bool) -> [TimeAtom] {
        let within = TimeAtom.difference(from: leave, to: arrive, most: reach)
        
        return isNegated ? within.negation() : [within]
    }
    
    /// For each periodic route, either an instant its period allows lies inside the trip, and the trip may take it, or
    /// none does, and it may not, or, where that is not read, it may or may not: one way for each choice.
    private func tripRoutes(_ periodic: [TripRoute], leave: Int, arrive: Int) -> [TripRoutes] {
        var ways = [TripRoutes(condition: .always, taken: [], undecided: [])]
        for route in periodic {
            guard let period = travel.routes[route.index].period else { continue }
            
            let read = reading(period, after: leave, before: arrive)
            let allowed = read?.allowing ?? TimeConstraint(allowing(period, after: leave, before: arrive))
            ways = ways.flatMap { way in
                let taken = TripRoutes(
                    condition: way.condition.and(allowed),
                    taken: way.taken + [route],
                    undecided: way.undecided
                )
                let untaken = read.map { read in
                    TripRoutes(condition: way.condition.and(read.barring), taken: way.taken, undecided: way.undecided)
                } ?? TripRoutes(condition: way.condition, taken: way.taken, undecided: way.undecided + [route])
                
                return [taken, untaken]
            }
        }
        
        return ways
    }
    
    /// The weakest and the strongest reach over the route sets and means the trip may have. A reach is the distance
    /// up to which a point is nearer than the travel time: `Bound(0)` where there is none, so only the stay's own
    /// instants are, and none where the travel time is 0.
    private func reach(
        _ place: String,
        _ other: String,
        routes: TripRoutes,
        means: [CodePointString?]
    ) -> (weakest: Bound, strongest: Bound) {
        var weakest = Bound(0)
        var strongest = Bound(0)
        var isFirst = true
        for choice in travel.choices(of: routes, means: means) {
            let time = travel.time(between: place, and: other, taking: choice.taken, means: choice.means)
            let reach = travel.reach(of: time)
            weakest = isFirst || reach.isTighter(than: weakest) ? reach : weakest
            strongest = isFirst || strongest.isTighter(than: reach) ? reach : strongest
            isFirst = false
        }
        
        return (weakest: weakest, strongest: strongest)
    }
    
    /// An instant the period allows lies after `leave` and before `arrive`: a node of its own placed there.
    private func allowing(_ period: Time, after leave: Int, before arrive: Int) -> [TimeAtom] {
        let node = table.makeNode()
        
        return reader.windows(of: period, for: node).flatMap { $0.membership(of: node) } + [
            .difference(from: node, to: leave, most: Bound(0, isStrict: true)),
            .difference(from: arrive, to: node, most: Bound(0, isStrict: true))
        ]
    }
    
    /// Where an instant the period allows lies after `leave` and before `arrive`, and where none does, each with the
    /// atoms that place the nodes the period's instants lean on, which hold wherever they are read
    /// (`StageTimeReader.window(of:)`, `StageWindow`). `nil` for a period that window does not read.
    private func reading(
        _ period: Time,
        after leave: Int,
        before arrive: Int
    ) -> (allowing: TimeConstraint, barring: TimeConstraint)? {
        guard let window = stageReader.window(of: .time(period)) else { return nil }
        
        let trip = window.narrowed(
            after: [(node: leave, isInclusive: false)],
            before: [(node: arrive, isInclusive: false)],
            from: window.origin
        )
        let read = [trip.meeting(.every, reader: reader), trip.emptiness(reader: reader)].map { form in
            form.constraints.reduce(TimeConstraint(trip.definitions)) { $0.and($1) }
        }
        
        return (allowing: read[0], barring: read[1])
    }
}
