//
//  RecordValidator.swift
//  Akasha
//

// The stages of AKASHA-1, Validation, as the record types give them: each type's form at the shape stage, then the
// reference, time and checks stages. The batch's own form, a record's `type` and `id`, the order of the stages and
// the refusal are AKASHA-1's, held by the batch applier; it runs each stage on what the one before it made, and
// refuses at the first that finds anything.
protocol RecordValidator {
    // The copy's records read into the forms of their types.
    associatedtype Canon
    // The histories those records allow.
    associatedtype History
    
    // Holds each record of the copy to its type's form, and the copy to what the shape stage counts across records,
    // each reason located by the copy. It runs even where the batch is not of its form, so that the refusal lists
    // every reason the stage finds; a record whose `type` is not a string or whose `id` is not of the id grammar has
    // its reason already.
    func shape(_ copy: WorldCopy) throws(StageRefusal<ShapeReason>) -> Canon
    func reference(_ canon: Canon) throws(StageRefusal<ReferenceReason>)
    func time(_ canon: Canon) throws(StageRefusal<TimeReason>) -> History
    func check(_ history: History) throws(StageRefusal<CheckReason>)
}
