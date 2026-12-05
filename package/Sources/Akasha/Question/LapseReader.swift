//
//  LapseReader.swift
//  Akasha
//

/// Reads the `lasts` of an effect and its lapse for one thing it stops, as an answer writes them (AKASHA-6, Answers;
/// AKASHA-5, Lapses), in one branch.
struct LapseReader {
    // MARK: - Property
    private let world: WorldHistory
    private let branch: String?
    private let history: History
    
    // MARK: - Initializer
    init(world: WorldHistory, branch: String?) {
        self.world = world
        self.branch = branch
        self.history = world.history.reading(in: branch)
    }
    
    // MARK: - Public
    /// `lasts` and `lapse` of the effect at `index` of the event, the lapse for knowing `knowing` where the effect is
    /// a `learns`; none where the effect holds no `lasts`.
    func members(of effect: Effect, at event: String, index: Int, knowing: Knowledge? = nil) -> [JSONMember] {
        guard let lasts = effect.lasts else { return [] }
        
        let range = history.timeRange(ofLapse: event, effect: index, of: effect.entity, stage: effect.stage)
        let truth = world.supervaluation.truth(ofLapse: effect, at: event, index: index, knowing: knowing, in: branch)
        let lapse = JSONObject(distinct: [
            JSONMember(name: "range", value: range?.json ?? .null),
            JSONMember(name: "truth", value: .string(truth.rawValue))
        ])
        
        return [
            JSONMember(name: "lasts", value: .object(lasts.object)),
            JSONMember(name: "lapse", value: .object(lapse))
        ]
    }
    
    // MARK: - Private
}
