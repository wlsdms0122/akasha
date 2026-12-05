//
//  RecordValidator.swift
//  Akasha
//

/// The stages of AKASHA-1, Validation, as the record types give them: each type's form at the shape stage, then the
/// reference, time and checks stages. The batch's own form, a record's `type` and `id`, the order of the stages and
/// the refusal are AKASHA-1's, held by the batch applier; it runs each stage on what the one before it made, and
/// refuses at the first that finds anything. The impact of a batch is read from the histories the stages make.
protocol RecordValidator {
    /// The copy's records read into the forms of their types.
    associatedtype Canon
    /// The histories those records allow.
    associatedtype History
    
    /// Holds each record of the copy to its type's form, and the copy to what the shape stage counts across records,
    /// each reason located by the copy. It runs even where the batch is not of its form, so that the refusal lists
    /// every reason the stage finds; a record whose `type` is not a string or whose `id` is not of the id grammar has
    /// its reason already.
    func shape(_ copy: WorldCopy) throws(StageRefusal<ShapeReason>) -> Canon
    func reference(_ canon: Canon) throws(StageRefusal<ReferenceReason>)
    func time(_ canon: Canon) throws(StageRefusal<TimeReason>) -> History
    func check(_ history: History) throws(StageRefusal<CheckReason>)
    /// The histories of a world as stored, held to every stage; `nil` where it does not pass one (AKASHA-7, Reading and
    /// changing the world).
    func history(of world: WorldCopy) -> History?
    /// The impact of an accepted batch (AKASHA-1, Acceptance): `changes` its records part, `puts` the ids of the
    /// records it puts, and `before` the histories of the world before it, `nil` where that world does not pass the
    /// stages.
    func impact(of changes: [RecordChange], puts: Set<String>, before: History?, after: History) -> Impact
}
