//
//  CalendarGrid.swift
//  Akasha
//

/// A calendar's granules on world time. A granule of a chain unit is named by its position: the index of its granule of
/// the first unit, which is numbered by every integer from 0 at the first unit's `first`, and below it each granule's
/// number inside its parent less that unit's `first`. Instants are counted from the calendar's start in granules of the
/// reference calendar's last unit, `tick` of them to one of its own last unit. Every number is exact: one past `Int`'s
/// range throws.
struct CalendarGrid: Equatable {
    // MARK: - Property
    let calendar: WorldCalendar
    let tick: Int
    /// Each unit's granule lengths in the calendar's own last unit, by number inside the parent or one where alike.
    let lengths: [[Int]]
    
    var levelCount: Int {
        lengths.count
    }
    
    // MARK: - Initializer
    init?(calendar: WorldCalendar, tick: Int) {
        guard let lengths = calendar.granuleLengths() else { return nil }
        
        self.calendar = calendar
        self.tick = tick
        self.lengths = lengths
    }
    
    // MARK: - Public
    /// Whether every granule of the unit at `level` has one length and one order of granules inside it.
    func isAlike(_ level: Int) -> Bool {
        lengths[level].count == 1
    }
    
    /// The length of the granule at `position` inside its parent, in the calendar's own last unit.
    func length(_ level: Int, at position: Int) -> Int {
        isAlike(level) ? lengths[level][0] : lengths[level][position]
    }
    
    /// How many granules of the unit after `level` the granule at `position` holds.
    func childCount(_ level: Int, at position: Int) -> Int {
        calendar.units[level + 1].per?.count(at: position) ?? 0
    }
    
    /// Its own last unit counted in reference granules, and back, rounded down.
    func instant(_ own: Int) throws(TimeOverflow) -> Int {
        try own.multiplied(by: tick)
    }
    
    func own(_ instant: Int) -> Int {
        instant.flooredDivision(by: tick)
    }
    
    /// The position at `level` of the granule holding `own`.
    func positions(holding own: Int, level: Int) throws(TimeOverflow) -> [Int] {
        let top = lengths[0][0]
        let first = own.flooredDivision(by: top)
        var rest = try own.subtracting(try first.multiplied(by: top))
        var positions = [first]
        for current in stride(from: 1, through: level, by: 1) {
            let count = childCount(current - 1, at: positions[current - 1])
            var child = 0
            if isAlike(current) {
                child = min(rest / lengths[current][0], count - 1)
                rest -= child * lengths[current][0]
            } else {
                while child < count - 1, rest >= lengths[current][child] {
                    rest -= lengths[current][child]
                    child += 1
                }
            }
            positions.append(child)
        }
        
        return positions
    }
    
    /// The start of the granule at `positions`, in its own last unit.
    func start(of positions: [Int]) throws(TimeOverflow) -> Int {
        var own = try positions[0].multiplied(by: lengths[0][0])
        for level in positions.indices.dropFirst() {
            own = try own.adding(try offset(before: positions[level], level: level))
        }
        
        return own
    }
    
    /// The granules of `level` counted from the one at position 0 of the first unit's granule 0.
    func index(of positions: [Int]) throws(TimeOverflow) -> Int {
        let level = positions.count - 1
        var index = try positions[0].multiplied(by: try descendants(of: 0, at: 0, to: level))
        for current in positions.indices.dropFirst() {
            for sibling in 0..<positions[current] {
                index = try index.adding(try descendants(of: current, at: sibling, to: level))
            }
        }
        
        return index
    }
    
    func positions(ofIndex index: Int, level: Int) throws(TimeOverflow) -> [Int] {
        let perFirst = try descendants(of: 0, at: 0, to: level)
        let first = index.flooredDivision(by: perFirst)
        var rest = try index.subtracting(try first.multiplied(by: perFirst))
        var positions = [first]
        for current in stride(from: 1, through: level, by: 1) {
            let count = childCount(current - 1, at: positions[current - 1])
            var child = 0
            while child < count - 1 {
                let held = try descendants(of: current, at: child, to: level)
                guard rest >= held else { break }
                
                rest -= held
                child += 1
            }
            positions.append(child)
        }
        
        return positions
    }
    
    /// How many granules of `target` the granule of `level` at `position` holds.
    func descendants(of level: Int, at position: Int, to target: Int) throws(TimeOverflow) -> Int {
        guard level < target else { return 1 }
        
        let count = childCount(level, at: position)
        guard !isAlike(level + 1) else {
            return try count.multiplied(by: try descendants(of: level + 1, at: 0, to: target))
        }
        
        var sum = 0
        for child in 0..<count {
            sum = try sum.adding(try descendants(of: level + 1, at: child, to: target))
        }
        
        return sum
    }
    
    /// The fewest granules of `level` after which they repeat: each granule holds as many children as the one that
    /// many after it. A granule's children and all below them follow from how many children it holds, since a count
    /// is read by the number inside the parent, so moving that many granules of `level` moves every granule of
    /// `level` and of the units after it onto one alike. It divides the granules of `level` one granule of the first
    /// unit holds.
    func period(of level: Int) throws(TimeOverflow) -> Int {
        guard !isAlike(level) else { return 1 }
        
        let count = try descendants(of: 0, at: 0, to: level)
        var children: [Int] = []
        for index in 0..<count {
            children.append(childCount(level, at: try positions(ofIndex: index, level: level)[level]))
        }
        
        return (1...count).first { candidate in
            count % candidate == 0 && children.indices.allSatisfy { children[$0] == children[($0 + candidate) % count] }
        } ?? count
    }
    
    /// The length of the granules before `position` inside one parent.
    func offset(before position: Int, level: Int) throws(TimeOverflow) -> Int {
        guard !isAlike(level) else { return try position.multiplied(by: lengths[level][0]) }
        
        var sum = 0
        for sibling in 0..<position {
            sum = try sum.adding(lengths[level][sibling])
        }
        
        return sum
    }
    
    /// A chain unit by its level, or a cycle with the index of the granule of its unit its `start` names.
    func unit(named name: String) throws(TimeOverflow) -> GridUnit {
        if let level = calendar.unitIndex(named: name) {
            return .chain(level: level)
        }
        guard let cycle = calendar.cycle(named: name), let level = calendar.unitIndex(named: cycle.unit) else {
            throw TimeOverflow()
        }
        
        let start = try index(of: try positions(of: cycle.start).compactMap { $0 })
        
        return .cycle(level: level, per: cycle.per, startIndex: start)
    }
    
    /// The positions a date names by level, `nil` for a unit it leaves out: each number less its unit's `first`, and
    /// in a date with an era the first unit's from the era's first granule, as 0.
    func positions(of date: CalendarDate) throws(TimeOverflow) -> [Int?] {
        var positions: [Int?] = []
        for (level, unit) in calendar.units.enumerated() {
            guard case let .number(number) = date.object[unit.name], let integer = number.integer else {
                positions.append(nil)
                continue
            }
            
            let base = level == 0 && date.object["era"] != nil ? 1 : unit.first
            positions.append(try integer.subtracting(base))
        }
        
        return positions
    }
    
    /// The date of the granule of the last unit holding `own`, as Akasha writes dates: every unit, no era.
    func date(holding own: Int) throws(TimeOverflow) -> JSONObject {
        let positions = try positions(holding: own, level: levelCount - 1)
        var members: [JSONMember] = []
        for (level, unit) in calendar.units.enumerated() {
            members.append(JSONMember(name: unit.name, value: JSONValue(try positions[level].adding(unit.first))))
        }
        
        return JSONObject(distinct: members)
    }
    
    // MARK: - Private
}
