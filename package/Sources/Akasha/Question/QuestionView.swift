//
//  QuestionView.swift
//  Akasha
//

/// What a question's input says of the world it is answered over, beside the question's own members: `branch`, the
/// branch it is answered in, and `marks`, points added to the histories while it is answered. The marks are placed in
/// the histories of the world the question reads and never in its canon, so no question lists one as an entry.
struct QuestionView {
    // MARK: - Property
    /// The world the question reads: the world asked, with the marks placed in its histories.
    let world: WorldHistory
    /// The branch the input names, in a world with branches.
    let branch: String?
    /// The marks placed in the histories of `world`.
    let marks: [Mark]
    /// The id of the event of each mark `marks` names, by its name, which an anchor `{"mark": <name>}` names the start
    /// of, read whole or not.
    let ids: [String: String]
    /// Each value of `branch` and `marks` at fault.
    let reasons: [QuestionReason]
    /// Whether marks read whole leave no history, so none is placed.
    let isUnplaced: Bool
    
    // MARK: - Initializer
    /// The view of the world as it is, without a branch or marks.
    init(world: WorldHistory) {
        self.world = world
        self.branch = nil
        self.marks = []
        self.ids = [:]
        self.reasons = []
        self.isUnplaced = false
    }
    
    /// The view `object`, a question's input, gives of `world`. `branch` is read only in a world with branches. The
    /// marks are read on their own and placed only where they are read whole, of their form and with every id and date
    /// they hold found in the world, so that placing them never reads a value at fault.
    init(_ object: inout FieldObject, world: WorldHistory) {
        let placer = MarkPlacer(world: world)
        let field = object.field("marks")
        var names: [String] = []
        if case let .object(written)? = field?.value {
            names = written.members.map(\.name)
        }
        let ids = placer.ids(for: names)
        let reader = FormReader(marks: ids)
        let marks = placer.marks(field, ids: ids, reader: reader)
        let reasons = QuestionInput.reasons(of: reader, in: world)
        let marked = marks.isEmpty || !reasons.isEmpty ? nil : placer.history(with: marks)
        
        let branchReader = FormReader()
        let branch = world.canon.branches.isEmpty ? nil : branchReader.id(object.field("branch"), of: .branch)
        
        self.world = marked ?? world
        self.branch = branch
        self.marks = marked == nil ? [] : marks
        self.ids = ids
        self.reasons = reasons + QuestionInput.reasons(of: branchReader, in: world)
        self.isUnplaced = !marks.isEmpty && reasons.isEmpty && marked == nil
    }
    
    // MARK: - Public
    // MARK: - Private
}
