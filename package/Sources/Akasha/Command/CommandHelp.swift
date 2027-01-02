//
//  CommandHelp.swift
//  Akasha
//

/// The text `help` writes: every command, the questions and the exit statuses, or one command and, for `apply`, each
/// record type with its fields, the forms of their values, example batches, the impact and the refusal, and for `ask`,
/// each question with the form of its input and of its answer.
struct CommandHelp {
    // MARK: - Property
    /// The commands, in the order help lists them.
    static var usages: [CommandUsage] {
        [
            CommandUsage(
                name: "init",
                arguments: "<world>",
                input: "none",
                output: "{} after making an empty world",
                details: [
                    "<world> is the path of the bundle to make, such as sollae.akasha. It must not exist."
                ]
            ),
            CommandUsage(
                name: "apply",
                arguments: "<world> [--dry-run] [--limit <name>=<n>]...",
                input: "a batch",
                output: "the impact of the accepted batch, or the refusal",
                details: [
                    #"A batch is {"rationale": <string>, "ops": [<op>]}, with at least one op."#,
                    #"An op is {"op": "put", "record": <record>} or {"op": "delete", "id": <id>}."#,
                    "A put inserts the record, or replaces the record with the same id whole.",
                    "The batch is checked in four phases, shape, reference, time and checks.",
                    "The first phase that finds a fault refuses the whole batch, and the world is left as it was.",
                    "With --dry-run it gives the same impact or refusal and leaves the world as it was."
                ] + limitDetails() + [
                    "The impact reads the world before and the world after under the same limits."
                ]
            ),
            CommandUsage(
                name: "ask",
                arguments: "<world> <question> [--with <batch file>] [--limit <name>=<n>]...",
                input: "the question's input",
                output: "the answer, or the refusal",
                details: [
                    "<question> is one of the questions below, and its input is a JSON object.",
                    "The forms the inputs use, such as <id>, <time>, <anchor>, <date>, <proposition>, <fluent pattern> "
                        + "and <mark>, are those akasha help apply gives.",
                    "With --with, the question is asked of the copy of the world the batch in the file leaves, as a "
                        + "dry run would leave it, and the world is left as it was.",
                    #"In a world with branches an input may also hold "branch": <branch id>, and is then answered "#
                        + "in that branch alone.",
                    #"Any input may also hold "marks": {<name>: <mark>}, each name of the id grammar: points added "#
                        + "to the histories while the question is answered, which are no records of the world, so no "
                        + #"answer lists one. Any anchor in the input, a mark's time included, may then be {"mark": "#
                        + #"<name>}, that mark's point. Marks that leave no history refuse at /marks."#,
                    #"<select> is {"type"?: <kind>, "entity"?: <entity id>, "place"?: <place id>, "during"?: "#
                        + "<time>}, at least one: it keeps the entries of a list every field it holds picks. type "
                        + "picks a record's type for find and search and an open question's kind for open, and the "
                        + "other questions take none. entity, place and during are an <event selector>'s fields, and "
                        + "pick an entry where they pick an event it rests on: for find and search the record where "
                        + "it is an event, for timeline the event, for changes the change's event, for claims the "
                        + "claim's event, and for open the events the open question names; one that rests on none is "
                        + #"not picked. With place or during each entry holds "picked": "true" or "open", where it is "#
                        + #"picked in every history or in some, and an id of find is then {"id": <id>, "picked": "#
                        + "<truth>}.",
                    pageDetail,
                    #"A refusal is {"refused": {"phase": "question", "reasons": [{"field": <JSON Pointer>, "#
                        + #""problem": <problem>}]}}: field points to a value at fault within the input, and problem "#
                        + #"is "missing", "extra", "form", "absent" or "mismatch", as at the shape and reference "#
                        + #"phases of akasha help apply, "time" for marks no history can place, or "unbounded" for a "#
                        + "fit whose answer would hold stretches without end."
                ] + limitDetails(beside: [branchesField]) + [
                    "Where a truth comes back undecided, ask again with the limits in limits_reached raised, "
                        + #"or ask truth with "subset" naming the records that bear on it, "#
                        + "which decides it where they do."
                ]
            ),
            CommandUsage(
                name: "export",
                arguments: "<world> <folder>",
                input: "none",
                output: "{} after writing the world's export into the folder, or the refusal",
                details: [
                    "<folder> must not exist. Export makes it and writes akasha.json, records/<id>.json and log.jsonl.",
                    "The export is text to read, compare or edit, and import makes a world from it."
                ]
            ),
            CommandUsage(
                name: "import",
                arguments: "<folder> <world> [--limit <name>=<n>]...",
                input: "none",
                output: "{} after making the world from the export in the folder, or the refusal",
                details: [
                    "<world> must not exist.",
                    "The export's records are checked as one batch applied to an empty world, and a refusal makes "
                        + "nothing."
                ] + limitDetails()
            ),
            CommandUsage(
                name: "help",
                arguments: "[<command>]",
                input: "none",
                output: "this text, or one command's",
                details: [
                    "akasha --help is the same as akasha help."
                ]
            ),
            CommandUsage(
                name: "--version",
                arguments: "",
                input: "none",
                output: #"{"version", "specification"}, the versions of this akasha"#,
                details: [
                    "version: this akasha's release",
                    "specification: the version of the specification it is written to, which it writes into the "
                        + "worlds it makes and changes, and export into akasha.json; a world of a later one is "
                        + "refused with the problem \"version\""
                ]
            )
        ]
    }
    
    /// What `--limit <name>=<n>` does, and the fields an output may hold at its top level beside its own: the limits
    /// it stopped at, and `fields`.
    private static func limitDetails(beside fields: [String] = []) -> [String] {
        [
            "With --limit <name>=<n>, the resource limit <name> is n, over the config file's value; akasha help "
                + "lists the limits with their defaults.",
            "Work that stops at a limit leaves a truth undecided, and the time phase refuses only a conflict it has "
                + "found.",
            "A larger limit decides more, and never changes what is decided.",
            "Fields an output may hold at its top level beside its own:",
            "  limits_reached: where some work stopped at a limit, the names of the limits it stopped at; a range, a "
                + #"length or ages is then an outer bound, a truth "undecided" may be one larger limits decide, and a "#
                + "list read from where points may lie, such as the fluents a reason gives or the events timeline "
                + "gives, may hold more"
        ] + fields
    }
    
    /// The answer of a question asked in each branch.
    private static var branchesField: String {
        let once = QuestionAsker.questions.filter { $0.type.isAnsweredOnce }.map(\.name)
        
        return #"  branches: in a world with branches, for a question asked without "branch", its answer in each "#
            + #"branch, as {"branches": [{"branch": <branch id>, ...}]}, each entry the answer's fields in that "#
            + "branch beside branch; \(once.joined(separator: ", ")) answer once, whether branch is given or not, but "
            + "find and search with a select that holds place or during"
    }
    
    /// What `page` is and does, with the list it cuts of each question that takes it.
    private static var pageDetail: String {
        let lists = QuestionAsker.questions.compactMap { name, type in type.list.map { "\($0) of \(name)" } }
        
        return #"<page> is {"size": <positive integer>, "skip"?: <non-negative integer>}, skip 0 where not given. "#
            + #"An input may hold "page": <page> where its answer lists the world's entries, which are the "#
            + "\(lists.joined(separator: ", ")). The list then holds only its entries at positions skip to skip + "
            + "size - 1, counted from 0 in its own order after select, and where entries follow them the answer "
            + #"holds "more": <integer> beside it, how many follow; a skip past the end gives an empty list. In a "#
            + "world with branches each branch's list is cut on its own. Without page the whole list is given."
    }
    
    /// Each resource limit with its default and what it counts, and where its value comes from.
    private static var limitLines: [String] {
        let width = ResourceLimit.allCases.map(\.name.count).max() ?? 0
        let defaults = ResourceLimit.allCases.map { String($0.defaultValue) }
        let defaultWidth = defaults.map(\.count).max() ?? 0
        let limits = zip(ResourceLimit.allCases, defaults).map { limit, value in
            let name = limit.name.padding(toLength: width, withPad: " ", startingAt: 0)
            let padding = String(repeating: " ", count: defaultWidth - value.count)
            
            return "  \(name)  \(padding)\(value)  \(limit.summary)"
        }
        
        return [
            "apply, ask and import take --limit <name>=<n>, any number of times with each name at most once, which "
                + "sets a resource limit, a bound on the command's work, to the positive integer n. The limits, "
                + "each with its default and what it counts:"
        ] + limits + [
            "",
            "A limit is the value --limit gives it, or else the value the config file gives it, or else its "
                + "default. The config file is $XDG_CONFIG_HOME/akasha/config.toml, or "
                + "$HOME/.config/akasha/config.toml where XDG_CONFIG_HOME is not an absolute path. It holds a "
                + "table [limits] of lines <name> = <n>, such as visits = 1_000_000, and # comments.",
            "",
            "A small limit answers quickly, and a larger one decides what a small one leaves undecided. "
                + #"An output made where some work stopped at a limit holds "limits_reached", the names of the "#
                + #"limits it stopped at, such as "limits_reached": ["visits"]."#
        ]
    }
    
    /// The names of the commands `help` can be given.
    static var names: Set<String> {
        Set(usages.map(\.name))
    }
    
    private let exitStatuses = [
        "  0  it answered, the batch was accepted, or what it makes was made",
        "  1  it refused, and the refusal is on standard output",
        "  2  it could not run: standard output is empty and one line on standard error says why"
    ]
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// The text of every command where `command` is `nil`, and otherwise of `command`, one of `names`.
    func text(of command: String?) -> String {
        guard let command, let usage = Self.usages.first(where: { $0.name == command }) else { return overview() }
        
        return lines(of: usage).joined(separator: "\n") + "\n"
    }
    
    // MARK: - Private
    private func overview() -> String {
        let usages = Self.usages
        let width = usages.map { synopsis(of: $0).count }.max() ?? 0
        let commands = usages.map { usage in
            let synopsis = synopsis(of: usage)
            let padding = String(repeating: " ", count: width - synopsis.count)
            
            return "  \(synopsis)\(padding)  input: \(usage.input); output: \(usage.output)"
        }
        let questions = QuestionAsker.questions.map(\.name).joined(separator: ", ")
        let lines = [
            "Akasha holds one fictional world's records, the canon, and answers what is true across the histories "
                + "they allow.",
            "",
            "Usage: akasha <command> <arguments>",
            "",
            "Commands, each with its input on standard input and its output on standard output:"
        ] + commands + [
            "",
            "Every command but help writes one JSON value, and reads JSON where it reads input.",
            ""
        ] + Self.limitLines + [
            "",
            "Questions for ask: \(questions).",
            "",
            "Exit statuses of every command but help:"
        ] + exitStatuses + [
            "",
            "Run akasha help <command> for one command, akasha help apply for the records, the forms of their "
                + "values, the impact and the refusal, and akasha help ask for the input and the answer of each "
                + "question."
        ]
        
        return lines.joined(separator: "\n") + "\n"
    }
    
    private func lines(of usage: CommandUsage) -> [String] {
        var lines = [
            "Usage: akasha \(synopsis(of: usage))",
            "",
            "Input: \(usage.input).",
            "Output: \(usage.output).",
            ""
        ] + usage.details
        
        if usage.name == "apply" {
            lines += RecordHelp.lines + OutputHelp.applyLines
        }
        if usage.name == "ask" {
            lines += OutputHelp.answerLines
        }
        if usage.name != "help" {
            lines += ["", "Exit statuses:"] + exitStatuses
        }
        
        return lines
    }
    
    private func synopsis(of usage: CommandUsage) -> String {
        usage.arguments.isEmpty ? usage.name : "\(usage.name) \(usage.arguments)"
    }
}
