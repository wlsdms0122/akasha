//
//  KnowerWay.swift
//  Akasha
//

/// A way a knower of `who` knows: its name, the event that gives it, the event it is a way of knowing where the
/// question asks of a proposition that is a `did` of it, in a world with branches the branch whose records give it,
/// and, for a `learns` way whose effect holds `lasts`, its `lasts` and `lapse` members.
struct KnowerWay {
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
    
    /// The strings a knower's ways are ordered by: the way's rank in the table of ways, its event, `of`, a way without
    /// it before one with it, and its branch.
    var order: [String] {
        [String(name.rank), event, of ?? "", branch ?? ""]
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
    // MARK: - Private
}
