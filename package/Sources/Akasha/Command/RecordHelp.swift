//
//  RecordHelp.swift
//  Akasha
//

/// What `help apply` writes after the command's details: each record type with its fields, the forms of their values,
/// which the questions' inputs use as well, and example batches.
enum RecordHelp {
    /// The lines, each section after a blank one.
    static var lines: [String] {
        var lines = [
            "",
            #"Records, each a JSON object holding "type", one of these, "id": <id> and the fields below it, "#
                + #""name"?: marking an optional one. A field its type does not give refuses."#
        ]
        for type in RecordType.allCases {
            lines += ["  \(type.rawValue)"] + fields(of: type).map { "    \($0)" }
        }
        
        return lines + [""] + forms + [""] + examples
    }
    
    private static let forms = [
        "Forms of the values, which the inputs of akasha help ask use as well:",
        "  <id> is a string of a-z, 0-9, _ and -, starting with a letter, at most 200 characters, and none of con, "
            + "prn, aux, nul, com1 to com9 and lpt1 to lpt9. No two records share an id.",
        "  <entity id>, <place id>, <event id>, <recurrence id>, <branch id> and <calendar id> are each the id of a "
            + #"record of that type, a place being an entity of kind "place"."#,
        "  <string> is a JSON string and <boolean> true or false. <integer> is a JSON number with no fraction or "
            + "exponent, from -(2^53 - 1) to 2^53 - 1, and <positive integer> one above 0.",
        "  <value> is any JSON value. An optional field written null refuses: leave it out.",
        #"  "stage"?: <event id> beside an entity names the stage of it that the exists start in that event begins; "#
            + "without it, a stage that holds the event or the point, which each history picks where several can, "
            + "one for every proposition at a point.",
        "  <date> is integers for the calendar's units from the first, without a gap, each inside its parent's "
            + #"count, such as {"year": 320, "month": 6, "day": 14}. It may hold "calendar": <calendar id> for a "#
            + #"calendar other than the reference one, and "era": <era name> to count the first unit from the era's "#
            + #"start. A partial date leaves out the first units and holds no era, such as {"month": 6}, every sixth "#
            + #"month; it stands only in an "at" form, and not in a recurrence's first or a calendar's or an era's "#
            + "start. The date a question takes is a whole date of the reference calendar without era.",
        #"  <span> is a count of calendar units, each a non-negative integer, such as {"day": 3} or {"month": 1, "#
            + #""day": 3}, which may hold "calendar": <calendar id> as a date may. {"day": 3} lasts at least three "#
            + "days and less than four. It may hold one cycle, and beside it only the cycle's unit and the units "
            + #"after that. Its unit is its finest key. Wherever a span goes, a range {"least": <span>, "most": "#
            + "<span>} may go, for a length known within bounds: its two spans are of one calendar and one unit, "
            + #"such as {"day": 40} and {"month": 2, "day": 0}, and from every granule of that unit least places no "#
            + "further than most, and from some granule less far.",
        "  <time> is one time form, or an array of at least one, all of which hold:",
        #"    {"at": <date>, "part"?: <part list>}: in the date's granule, or in that part of it"#,
        #"    {"after": <anchor>, "offset": <span>, "ordinal"?: true, "part"?: <part list>}: in the granule the span "#
            + "places after the anchor's, or in that part of it; with ordinal the anchor's granule counts as the "
            + #"first; "before" likewise"#,
        #"    {"after": <anchor>}: after the anchor's point, not at it, without end; "before" likewise"#,
        #"    {"part": <part list>}: in that part of any granule, such as at night"#,
        #"  <anchor> is an event's point, {"event": <event id>, "point": "start" | "end"}, or an event id alone: the "#
            + "event's end as the anchor of after, and its start everywhere else.",
        "  <anchor or time> is either: an anchor names a point, and a time the instants it allows; what is asked at "
            + "a time holds where it holds at some instant of them.",
        "  <part list> is a part's name, an array of names, each a part of the unit after the one before and every "
            + #"one but the last with from equal to to, or {"calendar": <calendar id>, "part": <name or array of "#
            + "names>} for another calendar's.",
        #"  <participant> is {"entity": <entity id>, "stage"?: <event id>, "role"?: <string>, "place"?: <place id>, "#
            + #""from"?: <anchor or time>, "to"?: <anchor or time>, "lived"?: <span>, "knows"?: false}: place where "#
            + "it is not the event's, from and to where its presence begins and ends inside the event, lived how "
            + "much of its own time it lives there, and knows false where taking part is no way of knowing the "
            + "event.",
        #"  <entity reference> is an entity id, such as "mara", or, to name one of its stages, "#
            + #"{"entity": <entity id>, "stage": <event id>} with both fields."#,
        #"  <effect> is one of these; each but exists may hold "stage"?: <event id> beside its entity, a relation's "#
            + "a:",
        #"    {"kind": "exists", "entity": <entity id>}: the start of its first stage, such as a birth, at the "#
            + "event's start",
        #"    {"kind": "exists", "entity": <entity id>, "ends": true, "stage"?: <event id>}: a stop of a stage, such "#
            + "as a death",
        #"    {"kind": "exists", "entity": <entity id>, "from": <event id> or [<event id>], "lived"?: <span>}: the "#
            + "start of a later stage, going on from the stop each from event holds",
        #"    {"kind": "attribute", "entity": <entity id>, "key": <string>, "value": <value>, "lasts"?: <span>}: the "#
            + "key has the value from then, null for none",
        #"    {"kind": "relation", "a": <entity id>, "relation": <string>, "b": <entity id>, "value"?: <value but "#
            + #"null>, "ends"?: true, "lasts"?: <span>}: a is relation of b from then, or with ends no longer; lasts "#
            + "only without ends",
        #"    {"kind": "location", "entity": <entity id>, "place": <place id>, "way"?: <string>, "means"?: "#
            + "<string>}: it is at the place at the event's end; way says how it got there, means what it came by, "
            + "at most one of them. means is that of the trip from its stay before: give it on an event of the "
            + "journey, for where it takes part in the event at that place it is there already and no trip has "
            + "the means",
        #"    {"kind": "learns", "entity": <entity id>, "of": <event id> or <event selector>, "from"?: <entity "#
            + #"reference>, "way"?: <string>, "ends"?: true, "lasts"?: <span>}: it comes to know the events of "#
            + #"picks, or with "that": <proposition> in place of of, the proposition; with ends it no longer knows, "#
            + "and holds no from, way or lasts",
        #"    {"kind": "says", "entity": <entity id>, "to"?: [<entity reference>], "that": <proposition>}: a claim, "#
            + "whose truth Akasha computes",
        #"    {"kind": "believes", "entity": <entity id>, "that": <proposition>, "ends"?: true, "lasts"?: <span>}: "#
            + "it believes that from then, or with ends no longer; lasts only without ends",
        "    lasts is how long what the effect starts holds where no other change stops it.",
        #"  <event selector> is {"entity"?: <entity id>, "place"?: <place id>, "during"?: <time>}, at least one: "#
            + "the events every field it holds picks. entity picks the events the entity takes part in, is involved "
            + "in, or is named by an effect's own field in, not inside its that; place those with a place, a "
            + "participant's place or a location effect's place within the place; during those whose start the time "
            + "allows. place and during may pick an event in some histories and not in others. Without ends it picks "
            + "only events that start no later than the effect's own event ends.",
        #"  <fluent> is {"kind": "attribute", "entity": <entity id>, "key": <string>, "value": <value>} or "#
            + #"{"kind": "relation", "a": <entity id>, "relation": <string>, "b": <entity id>, "value"?: <value but "#
            + "null>}.",
        "  <fluent pattern> is a fluent with any of its fields but kind left out, which matches every fluent of its "
            + "kind that has the values it gives.",
        #"  <proposition> is one of these; an object below that names an entity may hold "stage"?: <event id> beside "#
            + "it:",
        #"    {"did": {"entity"?: <entity id>, "event": <event id>, "role"?: <string>}}: the entity took part in the "#
            + "event, or without entity the event happened; stage and role only with entity",
        #"    {"says": {"entity": <entity id>, "that": <proposition>, "event": <event id>}}: the event has a says "#
            + "effect of the entity with that claim",
        #"    {"knows": {"entity"?: <entity id>, "event": <event id> or "that": <proposition>, "at": <anchor or "#
            + #"time>, "except"?: [<entity id>]}}: the entity knows it, or without entity someone but except who "#
            + "exists then does; stage only with entity, except only without. An entity named without stage may know "
            + "it after its end too",
        #"    {"believes": {"entity"?: <entity id>, "that": <proposition>, "at": <anchor or time>, "except"?: "#
            + "[<entity id>]}}: the same, of believing",
        #"    {"located": {"entity": <entity id>, "place": <place id>, "at": <anchor or time>}}: it is at the place "#
            + "or inside it",
        #"    {"exists": {"entity": <entity id>, "at": <anchor or time>}}: it is in world time there"#,
        #"    {"age": {"entity": <entity id>, "value": <integer>, "at": <anchor or time>, "calendar"?: <calendar "#
            + "id>}}: its age is value, in the first unit of the reference calendar or of calendar",
        #"    {"lived": {"entity": <entity id>, "from": <anchor>, "to": <anchor>, "value": <span>}}: it lives value "#
            + "of its own time from one to the other",
        #"    {"elapsed": {"from": <anchor>, "to": <anchor>, "value": <span>}}: to lies value after from, as an "#
            + "offset places it",
        #"    {"precedes": {"a": <event id>, "b": <event id>}}: a ends no later than b starts"#,
        #"    {"when": {"point": <anchor>, "time": <time>}}: the point lies where the time places it"#,
        #"    {"fluent": <fluent>, "stage"?: <event id>, "at": <anchor or time>}: the fluent holds"#,
        #"    {"not": <proposition>}: the proposition does not hold"#,
        #"    {"in": <branch id>, "holds": <proposition>}: it holds in that branch"#,
        #"    {"text": <string>, "truth"?: <boolean>}: the recorder says so; Akasha does not read it"#,
        #"  <mark> is {"time": <time>, "occurrence_of"?: <recurrence id>}, a point a question's input adds to the "#
            + #"histories while it is answered; there {"mark": <name>} is the anchor of its point, wherever the input "#
            + "holds an anchor."
    ]
    
    /// Batches, each from the line that starts `{"rationale"` to the line `]}`, after the line that says what it shows.
    private static let examples = [
        "Examples, each a batch accepted by the world the ones before it leave, from an empty one.",
        "A calendar, a place, a person and an event at a date. A world that holds any date or span holds one "
            + "calendar without base, the reference calendar.",
        #"{"rationale": "A calendar, a town, Ada and her birth", "ops": ["#,
        #"  {"op": "put", "record": {"type": "calendar", "id": "cal","#,
        #"    "units": [{"name": "year"}, {"name": "month", "per": 12}, {"name": "day", "per": 30}]}},"#,
        #"  {"op": "put", "record": {"type": "entity", "id": "millford", "kind": "place", "name": "Millford"}},"#,
        #"  {"op": "put", "record": {"type": "entity", "id": "ada", "kind": "person", "name": "Ada"}},"#,
        #"  {"op": "put", "record": {"type": "event", "id": "ev_ada_born", "summary": "Ada is born in Millford","#,
        #"    "time": {"at": {"year": 300, "month": 4, "day": 2}}, "place": "millford","#,
        #"    "effects": [{"kind": "exists", "entity": "ada"}]}}"#,
        "]}",
        "",
        "A person leaving a place, and a change of state. Where an entity is comes from its stays, never from an "
            + "attribute: taking part in an event puts it at the event's place over its presence, and a location "
            + "effect puts it at the place at the end of its event: a place until another location effect moves it, "
            + "anything else at that instant alone. Between its stays, where an entity is is open, but it is not at "
            + "a place from which a stay elsewhere lies nearer than the travel time. Two stays of one entity at "
            + "places neither inside the other lie at least the travel time the routes give apart, and not at one "
            + "instant where no route joins them, or the checks phase refuses. A location effect with way explains "
            + "the move it makes: neither bound holds across it. An attribute or relation effect starts a value at "
            + "the end of its event, which holds until another change stops it; before its first change a value is "
            + "open unless the entity's attributes or relations, or a statement, give it.",
        #"{"rationale": "Ada leaves Millford for Saltharbour, three days away by road, and keeps an inn there", "#
            + #""ops": ["#,
        #"  {"op": "put", "record": {"type": "entity", "id": "saltharbour", "kind": "place", "name": "Saltharbour"}},"#,
        #"  {"op": "put", "record": {"type": "route", "id": "rt_road", "a": "millford", "b": "saltharbour","#,
        #"    "travel": {"day": 3}}},"#,
        #"  {"op": "put", "record": {"type": "event", "id": "ev_ada_leaves", "summary": "Ada leaves Millford","#,
        #"    "time": {"at": {"year": 320, "month": 6, "day": 10}}, "place": "millford","#,
        #"    "participants": [{"entity": "ada"}]}},"#,
        #"  {"op": "put", "record": {"type": "event", "id": "ev_ada_arrives", "summary": "Ada reaches Saltharbour","#,
        #"    "time": {"after": "ev_ada_leaves", "offset": {"day": 4}}, "place": "saltharbour","#,
        #"    "effects": [{"kind": "location", "entity": "ada", "place": "saltharbour"},"#,
        #"      {"kind": "attribute", "entity": "ada", "key": "trade", "value": "innkeeper"}]}}"#,
        "]}"
    ]
    
    /// The fields of `type`, from its record's own form.
    static func fields(of type: RecordType) -> [String] {
        switch type {
        case .calendar:
            return WorldCalendar.fields
            
        case .entity:
            return Entity.fields
            
        case .event:
            return Event.fields
            
        case .route:
            return Route.fields
            
        case .statement:
            return Statement.fields
            
        case .recurrence:
            return Recurrence.fields
            
        case .rule:
            return Rule.fields
            
        case .question:
            return QuestionRecord.fields
            
        case .branch:
            return Branch.fields
        }
    }
}
