//
//  CalendarGrid.swift
//  Akasha
//

/// A calendar's granules on world time. A granule of a chain unit is named by its position: the index of its granule of
/// the first unit, which is numbered by every integer from 0 at the first unit's `first`, and below it each granule's
/// number inside its parent less that unit's `first`. Instants are counted from the calendar's start in granules of the
/// reference calendar's last unit, `tick` of them to one of its own last unit.
struct CalendarGrid: Equatable {
    // MARK: - Property
    let calendar: WorldCalendar
    let tick: BigInteger
    /// The calendar's granule lengths in each unit, by that unit's level.
    private let lengthTables: [[[BigInteger]]]
    
    /// Each unit's granule lengths in the calendar's own last unit, by number inside the parent or one where alike.
    var lengths: [[BigInteger]] {
        lengthTables[levelCount - 1]
    }
    
    var levelCount: Int {
        lengthTables.count
    }
    
    // MARK: - Initializer
    init(calendar: WorldCalendar, tick: BigInteger) {
        self.calendar = calendar
        self.tick = tick
        self.lengthTables = calendar.units.indices.map { calendar.granuleLengths(in: $0) }
    }
    
    // MARK: - Public
    /// Whether every granule of the unit at `level` has one length and one order of granules inside it.
    func isAlike(_ level: Int) -> Bool {
        lengths[level].count == 1
    }
    
    /// The length of the granule at `position` inside its parent, in the calendar's own last unit.
    func length(_ level: Int, at position: BigInteger) -> BigInteger {
        length(level, at: position, in: levelCount - 1)
    }
    
    /// How many granules of the unit after `level` the granule at `position` holds.
    func childCount(_ level: Int, at position: BigInteger) -> Int {
        calendar.units[level + 1].per?.count(at: position.intValue) ?? 0
    }
    
    /// Its own last unit counted in reference granules, and back, rounded down.
    func instant(_ own: BigInteger) -> BigInteger {
        own * tick
    }
    
    func own(_ instant: BigInteger) -> BigInteger {
        instant.flooredDivision(by: tick)
    }
    
    /// The position at `level` of the granule holding `own`.
    func positions(holding own: BigInteger, level: Int) -> [BigInteger] {
        positions(holding: own, level: level, in: levelCount - 1)
    }
    
    /// The start of the granule at `positions`, in its own last unit.
    func start(of positions: [BigInteger]) -> BigInteger {
        count(before: positions, in: levelCount - 1)
    }
    
    /// The granules of `level` counted from the one at position 0 of the first unit's granule 0.
    func index(of positions: [BigInteger]) -> BigInteger {
        count(before: positions, in: positions.count - 1)
    }
    
    func positions(ofIndex index: BigInteger, level: Int) -> [BigInteger] {
        positions(holding: index, level: level, in: level)
    }
    
    /// How many granules of `target` the granule of `level` at `position` holds.
    func descendants(of level: Int, at position: BigInteger, to target: Int) -> BigInteger {
        guard level < target else { return 1 }
        
        return length(level, at: position, in: target)
    }
    
    /// The deepest unit down to `level` whose granules are alike, as those of every unit above it are. Every unit
    /// above it counts by one count, so a span moves a start by the same length from each of its granules: spans
    /// place granules one of its granules apart from starts that far apart.
    func repeatingLevel(through level: Int) -> Int {
        var repeating = 0
        while repeating < level, isAlike(repeating + 1) {
            repeating += 1
        }
        
        return repeating
    }
    
    /// The deepest unit after `level` and before `unit` that counts its granules by their parent's number, so that a
    /// number kept from one parent may be past the last of another; `nil` where every one counts by one count.
    func varyingLevel(after level: Int, before unit: Int) -> Int? {
        (0..<unit).last { $0 > level && isCountedByParent($0) }
    }
    
    /// Whether the unit at `level` counts its granules by their parent's number.
    func isCountedByParent(_ level: Int) -> Bool {
        guard level < levelCount, case .byParent? = calendar.units[level].per else { return false }
        
        return true
    }
    
    /// The fewest granules of `level` after which they repeat: each granule holds as many children as the one that
    /// many after it, and its children and all below them follow from how many it holds, a count being read by the
    /// number inside the parent. Where they differ, the next unit counts by parent, so `level` has one count, every
    /// parent holds the list of counts in order, and the fewest is the list's least rotation onto itself, which
    /// divides the granules of `level` one granule of the first unit holds.
    func period(of level: Int) -> BigInteger {
        guard !isAlike(level), case let .byParent(counts) = calendar.units[level + 1].per else { return 1 }
        
        let period = (1...counts.count).first { candidate in
            counts.count % candidate == 0 && counts.indices.allSatisfy {
                counts[$0] == counts[($0 + candidate) % counts.count]
            }
        }
        
        return BigInteger(period ?? counts.count)
    }
    
    /// The length of the granules before `position` inside one parent.
    func offset(before position: BigInteger, level: Int) -> BigInteger {
        offset(before: position, level: level, in: levelCount - 1)
    }
    
    /// A chain unit by its level, or a cycle with the index of the granule of its unit its `start` names. `name` is a
    /// unit or cycle of the calendar, as the shape phase holds every span's and date's.
    func unit(named name: String) -> GridUnit {
        if let level = calendar.unitIndex(named: name) {
            return .chain(level: level)
        }
        guard let cycle = calendar.cycle(named: name), let level = calendar.unitIndex(named: cycle.unit) else {
            preconditionFailure("\(name) names no unit or cycle of the calendar")
        }
        
        let start = index(of: positions(of: cycle.start).compactMap { $0 })
        
        return .cycle(level: level, per: BigInteger(cycle.per), startIndex: start)
    }
    
    /// The positions a date names by level, `nil` for a unit it leaves out: each number less its unit's `first`, and
    /// in a date with an era the first unit's from the era's first granule, as 0.
    func positions(of date: CalendarDate) -> [BigInteger?] {
        var positions: [BigInteger?] = []
        for (level, unit) in calendar.units.enumerated() {
            guard case let .number(number) = date.object[unit.name], let integer = number.integer else {
                positions.append(nil)
                continue
            }
            
            let base = level == 0 && date.object["era"] != nil ? 1 : unit.first
            positions.append(BigInteger(integer) - BigInteger(base))
        }
        
        return positions
    }
    
    /// The date of the granule of the last unit holding `own`, as Akasha writes dates: every unit, no era.
    func date(holding own: BigInteger) -> JSONObject {
        let positions = positions(holding: own, level: levelCount - 1)
        var members: [JSONMember] = []
        for (level, unit) in calendar.units.enumerated() {
            members.append(JSONMember(name: unit.name, value: JSONValue(positions[level] + BigInteger(unit.first))))
        }
        
        return JSONObject(distinct: members)
    }
    
    // MARK: - Private
    /// The length of the granule of `level` at `position` inside its parent, in granules of `target`.
    private func length(_ level: Int, at position: BigInteger, in target: Int) -> BigInteger {
        let lengths = lengthTables[target][level]
        
        return lengths.count == 1 ? lengths[0] : lengths[Int(position)]
    }
    
    /// The length of the granules of `level` before `position` inside one parent, in granules of `target`.
    private func offset(before position: BigInteger, level: Int, in target: Int) -> BigInteger {
        let lengths = lengthTables[target][level]
        guard lengths.count > 1 else { return position * lengths[0] }
        
        return lengths[0..<Int(position)].reduce(0, +)
    }
    
    /// The granules of `target` before the granule at `positions`, from position 0 of the first unit's granule 0.
    private func count(before positions: [BigInteger], in target: Int) -> BigInteger {
        var count = positions[0] * lengthTables[target][0][0]
        for level in positions.indices.dropFirst() {
            count += offset(before: positions[level], level: level, in: target)
        }
        
        return count
    }
    
    /// The positions down to `level` of the granule holding the granule of `target` that has `count` granules of
    /// `target` before it from position 0 of the first unit's granule 0.
    private func positions(holding count: BigInteger, level: Int, in target: Int) -> [BigInteger] {
        let lengths = lengthTables[target]
        let top = lengths[0][0]
        let first = count.flooredDivision(by: top)
        var rest = count - first * top
        var positions = [first]
        for current in stride(from: 1, through: level, by: 1) {
            let children = BigInteger(childCount(current - 1, at: positions[current - 1]))
            var child: BigInteger = 0
            if lengths[current].count == 1 {
                child = min(rest / lengths[current][0], children - 1)
                rest -= child * lengths[current][0]
            } else {
                while child < children - 1, rest >= lengths[current][Int(child)] {
                    rest -= lengths[current][Int(child)]
                    child += 1
                }
            }
            positions.append(child)
        }
        
        return positions
    }
}
