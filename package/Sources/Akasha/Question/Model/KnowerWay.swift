//
//  KnowerWay.swift
//  Akasha
//

/// A way a knower of `who` knows (AKASHA-6, Questions): its name, the event that gives it, the event it is a way of
/// knowing where the question asks of a proposition that is a `did` of it, in a world with branches the branch whose
/// records give it, and, for a `learns` way whose effect holds `lasts`, its `lasts` and `lapse` members.
struct KnowerWay: Equatable {
    // MARK: - Property
    let name: KnowingWayName
    let event: String
    let of: String?
    let branch: String?
    let lapse: [JSONMember]
    
    var json: JSONValue {
        var members = [
            JSONMember(name: "way", value: .string(name.rawValue)),
            JSONMember(name: "event", value: .string(event))
        ]
        if let of {
            members.append(JSONMember(name: "of", value: .string(of)))
        }
        if let branch {
            members.append(JSONMember(name: "branch", value: .string(branch)))
        }
        
        return .object(JSONObject(distinct: members + lapse))
    }
    
    // MARK: - Initializer
    init(name: KnowingWayName, event: String, of: String?, branch: String?, lapse: [JSONMember] = []) {
        self.name = name
        self.event = event
        self.of = of
        self.branch = branch
        self.lapse = lapse
    }
    
    // MARK: - Public
    /// Ordered as the tables of ways, then by event, a way without `of` before one with it, and then by branch.
    func precedes(_ other: KnowerWay) -> Bool {
        if name != other.name {
            return name.rank < other.name.rank
        }
        if event != other.event {
            return event.utf8.lexicographicallyPrecedes(other.event.utf8)
        }
        if (of == nil) != (other.of == nil) {
            return of == nil
        }
        
        return (branch ?? "").utf8.lexicographicallyPrecedes((other.branch ?? "").utf8)
    }
    
    // MARK: - Private
}
