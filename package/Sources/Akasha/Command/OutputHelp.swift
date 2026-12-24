//
//  OutputHelp.swift
//  Akasha
//

/// What help writes of the outputs: for `ask` each question with its input, the form of its answer and what each field
/// Akasha writes in it holds, and the forms of the values answers hold; for `apply` the parts of the impact and the
/// reasons of a refusal at each phase. Each output's lines are its own type's.
enum OutputHelp {
    /// The questions and the forms of the values answers hold, each section after a blank line.
    static var answerLines: [String] {
        var lines = [
            "",
            "Questions, each with its input, the form of its answer and what each field Akasha writes in it holds, "
                + "a field inside another indented below it:"
        ]
        for (name, type) in QuestionAsker.questions {
            lines += ["  \(name)", "    input: \(type.input)", "    answer: \(type.answer)"]
            lines += type.answerFields.map { "      \($0)" }
        }
        
        return lines + [""] + forms
    }
    
    /// The impact and the refusal, each section after a blank line.
    static var applyLines: [String] {
        let parts = Impact.parts
        let form = parts.map { #""\#($0.name)": [...]"# }.joined(separator: ", ")
        var lines = [
            "",
            "The impact, the output of an accepted batch, is what differs between the world before and the world "
                + "after: {\(form)}, each part a list of entries of the form its line gives. Where the world before "
                + "does not pass the phases, every part but records is empty. In a world with branches, each entry "
                + #"of age, fluent, truth and open also holds "branch": <branch id>, the branch it is read in. The "#
                + "forms <range>, <ages>, <bound> and <truth> are those akasha help ask gives."
        ]
        for part in parts {
            lines += ["  \(part.name): [\(part.form)], \(part.lists)"] + part.fields.map { "    \($0)" }
        }
        lines += ["", "A refusal is \(Refusal.form):"] + Refusal.fields.map { "  \($0)" }
        lines += ["", "Reasons at each phase, ordered by their fields in the order given:"]
        for (phase, type) in reasons {
            lines += ["  \(phase): \(type.form)"] + type.fields.map { "    \($0)" }
        }
        
        return lines + checks
    }
    
    /// Each check with what a failure is and the fields its reason holds beside `check`, after the checks phase's own
    /// fields, the last phase's.
    private static var checks: [String] {
        ["    \(TravelCheck.name): \(TravelCheck.summary):"] + TravelCheck.fields.map { "      \($0)" }
    }
    
    /// The reasons of each phase, in the order the phases run.
    private static let reasons: [(phase: String, type: any PhaseReason.Type)] = [
        ("shape", ShapeReason.self),
        ("reference", ReferenceReason.self),
        ("time", TimeReason.self),
        ("checks", CheckReason.self)
    ]
    
    private static let forms = [
        "Forms of the values answers hold, which the impact and the refusals of akasha help apply hold as well:",
        #"  <range> is {"earliest": <date> | null, "latest": <date> | null}: where a point lies over the histories "#
            + "the records allow, each end a date of the reference calendar to its last unit: earliest the granule of "
            + "the earliest instant it can lie at, latest that of the latest, null where it is unbounded on that side. "
            + "An event's range is its start's earliest and its end's latest.",
        #"  <length> is {"least": <bound> | null, "most": <bound> | null}: the time from one point to another over "#
            + "the histories, least the greatest no length is below and most the least none is above, null where it "
            + "is unbounded on that side.",
        #"  <bound> is {"value": <integer>, "strict": <boolean>}: a count of granules of the reference calendar's "#
            + "last unit, strict where no history reaches value itself.",
        #"  <ages> is {"least": <integer> | null, "most": <integer> | null}: the least and the most of an entity's "#
            + "age at a point, in the first unit of the reference calendar, over the histories in which it has one, "
            + "null where it is unbounded on that side.",
        #"  <truth> is "true": it holds in every history the records allow; "false": in none; "open": in some and "#
            + #"not in others; "undecided": not decided within this implementation's limits, or, with subset, by the "#
            + #"records it names; "not-in-canon": a truth item names an id the world does not hold, or a record "#
            + "not of the type or kind its field requires.",
        #"  <lapse> is {"range": <range> | null, "truth": <truth>}: the point where what an effect with lasts "#
            + "starts runs out, for one thing it stops: range its range over the histories in which the effect's "
            + #"stage reaches it, null where in none, and truth "true" where it stops the thing in every history, "#
            + #""false" in none, "open" otherwise."#,
        "  <record>, <id>, <date>, <span>, <anchor>, <fluent>, <proposition> and <participant> are the forms akasha "
            + "help apply gives.",
        "  A list is in ascending code point order of its entries' first field, or of the entries where they are "
            + "ids, each once, unless its line gives another order."
    ]
}
