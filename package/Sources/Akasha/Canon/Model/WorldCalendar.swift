//
//  WorldCalendar.swift
//  Akasha
//

/// A record of type `calendar`: a chain of units from the biggest, the cycles beside it, the parts of its units and
/// cycles, and its eras. Named apart from Foundation's `Calendar`.
struct WorldCalendar: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""units": [<unit>], at least one, the biggest first"#,
        #""epoch"?: <string>, what the first unit counts from, for people; Akasha does not read it"#,
        #""cycles"?: [{"name": <string>, "unit": <unit name>, "per": <positive integer>, "start": <date>}], units "#
            + "that repeat beside the chain, each per granules of unit long, such as a week; start, a date of this "
            + "calendar down to unit, is the first granule of unit of one cycle",
        #""parts"?: [{"name": <string>, "of": <unit or cycle name>, "from": <integer>, "to": <integer>}], named "#
            + "stretches of every granule of of, such as a night or a season; from and to number the unit after of, "
            + "or a cycle's unit",
        #""eras"?: [{"name": <string>, "start": <time>}], each counting the first unit from the point its start "#
            + "places",
        #""age"?: {"unit": <unit name>, "first"?: <integer>}, ages counted from the start of the granule of unit "#
            + "that holds the birth, the first granule counting as first, 0 without it",
        #""base"?: {"calendar": <calendar id>, "unit": <unit name>, "count": <positive integer>}, for another "#
            + "calendar than the reference one: one granule of its last unit lasts count granules of unit of that "
            + "calendar",
        #""start": <anchor, date or time>, given with "base" and only with it: where its first unit's granule "#
            + "numbered first begins",
        #"A unit is {"name": <string>, "per": <positive integer> or [<positive integer>], "first"?: <integer>}. per, "#
            + "how many of it one granule of the unit before holds, is left out on the first unit and given on "
            + "every other; an array gives one count for each granule of the unit before, which is not the first "
            + "and has an integer per. first is the number of the first of it inside its parent, 1 without it.",
        "Every unit, cycle, part and era has its own name, and no unit or cycle is named era, calendar, least or "
            + "most."
    ]
    /// Its fields Akasha computes nothing from, which are for people.
    static let unreadFields: Set<String> = ["epoch"]
    
    /// At least one.
    let units: [CalendarUnit]
    let cycles: [CalendarCycle]
    let parts: [CalendarPart]
    let eras: [CalendarEra]
    let age: CalendarAge?
    /// Another calendar's alone; the calendar without it is the world's reference calendar.
    let base: CalendarBase?
    let start: CalendarStart?
    
    // MARK: - Initializer
    /// The rules across its own fields are held once every field reads.
    init?(_ object: inout FieldObject, reader: FormReader) {
        let problemStart = reader.problemCount
        _ = reader.string(object.field("epoch"))
        let unitFields = reader.array(object.required("units", in: reader))
        if unitFields?.isEmpty == true {
            reader.report(.form, at: object.pointer.appending("units"))
        }
        let units = unitFields?.enumerated().compactMap { index, field in
            CalendarUnit(field, isFirst: index == 0, reader: reader)
        }
        let cycles = reader.array(object.field("cycles"))?.compactMap { CalendarCycle($0, reader: reader) }
        let parts = reader.array(object.field("parts"))?.compactMap { CalendarPart($0, reader: reader) }
        let eras = reader.array(object.field("eras"))?.compactMap { CalendarEra($0, reader: reader) }
        let age = CalendarAge(object.field("age"), reader: reader)
        let base = CalendarBase(object.field("base"), reader: reader)
        // Another calendar has `start` with its `base`; on the reference calendar it is `extra`.
        let start = object.holds("base") ? CalendarStart(object.required("start", in: reader), reader: reader) : nil
        guard reader.problemCount == problemStart, let units else { return nil }
        
        self.units = units
        self.cycles = cycles ?? []
        self.parts = parts ?? []
        self.eras = eras ?? []
        self.age = age
        self.base = base
        self.start = start
        holdChain(at: object.pointer, reader: reader)
        holdNames(at: object.pointer, reader: reader)
        holdCycles(at: object.pointer, reader: reader)
        holdParts(at: object.pointer, reader: reader)
        if let age, unitIndex(named: age.unit) == nil {
            reader.report(.form, at: object.pointer.appending("age").appending("unit"))
        }
        guard reader.problemCount == problemStart else { return nil }
    }
    
    // MARK: - Public
    /// The index in the chain of the unit `name`.
    func unitIndex(named name: String) -> Int? {
        units.firstIndex { isName($0.name, name) }
    }
    
    func cycle(named name: String) -> CalendarCycle? {
        cycles.first { isName($0.name, name) }
    }
    
    func part(named name: String) -> CalendarPart? {
        parts.first { isName($0.name, name) }
    }
    
    func era(named name: String) -> CalendarEra? {
        eras.first { isName($0.name, name) }
    }
    
    /// The numbers of the unit at `index` inside its parent numbered `parentNumber`, inside any parent where that is
    /// `nil`; `nil` for the first unit, whose granules are numbered by every integer.
    func numbers(of index: Int, inParentNumbered parentNumber: Int?) -> ClosedRange<Int>? {
        let unit = units[index]
        guard let per = unit.per else { return nil }
        
        let position = parentNumber.map { $0 - units[index - 1].first }
        
        return unit.first...(unit.first + per.count(at: position) - 1)
    }
    
    /// The unit after a chain unit, or a cycle's unit; a chain's last unit has none.
    func subUnit(of name: String) -> String? {
        if let cycle = cycle(named: name) {
            return cycle.unit
        }
        guard let index = unitIndex(named: name), index + 1 < units.count else { return nil }
        
        return units[index + 1].name
    }
    
    /// The shortest and the longest granule of the unit or cycle `name`, counted in granules of the last unit.
    func lengths(of name: String) -> ClosedRange<BigInteger>? {
        if let cycle = cycle(named: name) {
            guard let index = unitIndex(named: cycle.unit) else { return nil }
            
            var first: BigInteger = 0
            if case let .number(number) = cycle.start.object[units[index].name], let integer = number.integer {
                first = BigInteger(integer - units[index].first)
            }
            let lengths = granuleLengths(in: units.count - 1)[index]
            
            return Self.lengths(ofCycleOf: BigInteger(cycle.per), from: first, over: lengths)
        }
        guard let index = unitIndex(named: name) else { return nil }
        
        let lengths = granuleLengths(in: units.count - 1)[index]
        
        return (lengths.min() ?? 1)...(lengths.max() ?? 1)
    }
    
    /// Each unit's granule lengths, down to the unit at `target`, in granules of that unit, by its number inside its
    /// parent from its `first`, or one where all are alike. A unit counted by parent is held by a unit counted by one
    /// count, so its own granules are alike, and a granule's length and inner order follow from its own number alone.
    func granuleLengths(in target: Int) -> [[BigInteger]] {
        var lengths: [[BigInteger]] = Array(repeating: [1], count: target + 1)
        for index in (0..<target).reversed() {
            let children = lengths[index + 1]
            switch units[index + 1].per {
            case let .constant(count) where children.count == 1:
                lengths[index] = [children[0] * BigInteger(count)]
                
            case .constant:
                lengths[index] = [children.reduce(0, +)]
                
            case let .byParent(counts):
                lengths[index] = counts.map { children[0] * BigInteger($0) }
                
            case .none:
                break
            }
        }
        
        return lengths
    }
    
    /// The shortest and the longest granule of a cycle of `per` granules of a unit, one of which begins at the one
    /// numbered `first`, from 0, inside its parent: `lengths` are the unit's by that number, one where all are alike.
    /// The cycle's granules begin at the numbers a step of `per` reaches from `first`, round and round the parent.
    static func lengths(
        ofCycleOf per: BigInteger,
        from first: BigInteger,
        over lengths: [BigInteger]
    ) -> ClosedRange<BigInteger> {
        let count = BigInteger(lengths.count)
        // How long the granules before each number of a parent and the one after it are.
        var before: [BigInteger] = [0]
        for length in lengths + lengths {
            before.append(before[before.count - 1] + length)
        }
        let whole = per.flooredDivision(by: count) * before[lengths.count]
        let rest = Int(per - per.flooredDivision(by: count) * count)
        let start = Int(first - first.flooredDivision(by: count) * count)
        var number = start
        var least = whole + before[start + rest] - before[start]
        var most = least
        repeat {
            let length = whole + before[number + rest] - before[number]
            least = min(least, length)
            most = max(most, length)
            number = (number + rest) % lengths.count
        } while number != start
        
        return least...most
    }
    
    // MARK: - Private
    /// Names compare by code points, as ids and keys do.
    private func isName(_ name: String, _ other: String) -> Bool {
        name.utf8.elementsEqual(other.utf8)
    }
    
    /// `per` is an array only after a unit that is not the first and has an integer `per`, with that many entries.
    private func holdChain(at pointer: JSONPointer, reader: FormReader) {
        for index in units.indices.dropFirst() {
            guard case let .byParent(counts) = units[index].per else { continue }
            
            if index == 1 || units[index - 1].per != .constant(counts.count) {
                reader.report(.form, at: pointer.appending("units").appending(index).appending("per"))
            }
        }
    }
    
    /// Every unit, cycle, part and era has its own name, and no unit or cycle is named `era` or `calendar`, the keys a
    /// date holds besides units, or `least` or `most`, the keys of a range of spans; a name taken before is refused at
    /// the later one.
    private func holdNames(at pointer: JSONPointer, reader: FormReader) {
        var taken: Set<[UInt8]> = []
        for (index, unit) in units.enumerated() {
            let namePointer = pointer.appending("units").appending(index).appending("name")
            holdName(unit.name, isKeyAllowed: false, at: namePointer, taken: &taken, reader: reader)
        }
        for (index, cycle) in cycles.enumerated() {
            let namePointer = pointer.appending("cycles").appending(index).appending("name")
            holdName(cycle.name, isKeyAllowed: false, at: namePointer, taken: &taken, reader: reader)
        }
        for (index, part) in parts.enumerated() {
            let namePointer = pointer.appending("parts").appending(index).appending("name")
            holdName(part.name, isKeyAllowed: true, at: namePointer, taken: &taken, reader: reader)
        }
        for (index, era) in eras.enumerated() {
            let namePointer = pointer.appending("eras").appending(index).appending("name")
            holdName(era.name, isKeyAllowed: true, at: namePointer, taken: &taken, reader: reader)
        }
    }
    
    /// `isKeyAllowed` where the name may be one of the keys a date or a span holds besides units and cycles.
    private func holdName(
        _ name: String,
        isKeyAllowed: Bool,
        at pointer: JSONPointer,
        taken: inout Set<[UInt8]>,
        reader: FormReader
    ) {
        let isKey = ["era", "calendar", "least", "most"].contains { isName($0, name) }
        let isTaken = !taken.insert(Array(name.utf8)).inserted
        if isTaken || isKey && !isKeyAllowed {
            reader.report(.form, at: pointer)
        }
    }
    
    /// A cycle counts a chain unit, and its `start` is a date of its own calendar, so without `calendar`, whose unit
    /// is that unit.
    private func holdCycles(at pointer: JSONPointer, reader: FormReader) {
        for (index, cycle) in cycles.enumerated() {
            let cyclePointer = pointer.appending("cycles").appending(index)
            guard unitIndex(named: cycle.unit) != nil else {
                reader.report(.form, at: cyclePointer.appending("unit"))
                continue
            }
            
            let startPointer = cyclePointer.appending("start")
            guard cycle.start.calendar == nil else {
                reader.report(.form, at: startPointer)
                continue
            }
            let unit = cycle.start.unit(in: self, at: startPointer, isPartialAllowed: false, reader: reader)
            if let unit, !isName(unit, cycle.unit) {
                reader.report(.form, at: startPointer)
            }
        }
    }
    
    /// A part is of a unit with a sub-unit or of a cycle, and its `from` and `to` lie in the numbers of the sub-unit
    /// that the granule of `of` holding the fewest sub-granules holds.
    private func holdParts(at pointer: JSONPointer, reader: FormReader) {
        for (index, part) in parts.enumerated() {
            let partPointer = pointer.appending("parts").appending(index)
            guard let numbers = subUnitNumbers(of: part.of) else {
                reader.report(.form, at: partPointer.appending("of"))
                continue
            }
            
            if !numbers.contains(part.from) {
                reader.report(.form, at: partPointer.appending("from"))
            }
            if !numbers.contains(part.to) {
                reader.report(.form, at: partPointer.appending("to"))
            }
        }
    }
    
    /// Inside one granule of a cycle the sub-unit runs from 1, and inside one of a chain unit from its `first`.
    private func subUnitNumbers(of name: String) -> ClosedRange<Int>? {
        if let cycle = cycle(named: name) {
            return 1...cycle.per
        }
        guard let index = unitIndex(named: name), index + 1 < units.count, let per = units[index + 1].per else {
            return nil
        }
        
        let first = units[index + 1].first
        
        return first...(first + per.smallest - 1)
    }
}
