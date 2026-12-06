//
//  CommandHelp.swift
//  Akasha
//

/// The text `help` writes (AKASHA-10, Commands): every command, the questions and the exit statuses, or one command
/// and, for `ask`, each question with the form of its input (AKASHA-6, Questions).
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
                arguments: "<world> [--dry-run] [--search <n>]",
                input: "a batch",
                output: "the impact of the accepted batch, or the refusal",
                details: [
                    #"A batch is {"rationale": <string>, "ops": [<op>]}, with at least one op (AKASHA-1)."#,
                    #"An op is {"op": "put", "record": <record>} or {"op": "delete", "id": <id>}."#,
                    "A put inserts the record, or replaces the record with the same id whole.",
                    "The batch is checked in four phases, shape, reference, time and checks.",
                    "The first phase that finds a fault refuses the whole batch, and the world is left as it was.",
                    #"A refusal is {"refused": {"phase": <phase>, "reasons": [<reason>]}}."#,
                    "With --dry-run it gives the same impact or refusal and leaves the world as it was."
                ] + searchDetails + [
                    "The impact reads the world before and the world after under the same n."
                ]
            ),
            CommandUsage(
                name: "ask",
                arguments: "<world> <question> [--with <batch file>] [--search <n>]",
                input: "the question's input",
                output: "the answer, or the refusal",
                details: [
                    "<question> is one of the questions below, and its input is a JSON object (AKASHA-6).",
                    "With --with, the question is asked of the copy of the world the batch in the file leaves, as a "
                        + "dry run would leave it, and the world is left as it was.",
                    #"In a world with branches an input may also hold "branch": <branch id>. Without it, a question "#
                        + #"is answered in each branch, as {"branches": [{"branch": <id>, ...}]}."#,
                    #"A refusal is {"refused": {"phase": "question", "reasons": [{"field": <JSON Pointer>, "#
                        + #""problem": <problem>}]}}."#
                ] + searchDetails + [
                    #"Where a truth comes back undecided, ask again with a larger --search, "#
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
                arguments: "<folder> <world> [--search <n>]",
                input: "none",
                output: "{} after making the world from the export in the folder, or the refusal",
                details: [
                    "<world> must not exist.",
                    "The export's records are checked as one batch applied to an empty world, and a refusal makes "
                        + "nothing."
                ] + searchDetails
            ),
            CommandUsage(
                name: "help",
                arguments: "[<command>]",
                input: "none",
                output: "this text, or one command's",
                details: [
                    "akasha --help is the same as akasha help."
                ]
            )
        ]
    }
    
    /// What `--search <n>` does (AKASHA-10, Search limit), with the implementation's default.
    private static var searchDetails: [String] {
        [
            "With --search <n>, each search for a history visits at most n branches "
                + "(default \(WorkBudget.defaultSearch)), and every other bound on the command's work grows with n.",
            "A search that stops leaves a truth undecided, and the time phase refuses only a conflict it has found.",
            "A larger n decides more, and never changes what is decided.",
            #"Where some work stopped at a bound, the output's top-level object also holds "cut": true; a range "#
                + "is then an outer bound and a list of fluents may hold more than are in force."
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
            "",
            "apply, ask and import take --search <n>, the branches each search for a history visits before it "
                + "stops (default \(WorkBudget.defaultSearch)), which every other bound on their work grows with: "
                + "a small n answers quickly, and a larger one decides what a small one leaves undecided. "
                + #"An output made where some work stopped at a bound holds "cut": true."#,
            "",
            "Questions for ask: \(questions).",
            "",
            "Exit statuses of every command but help:"
        ] + exitStatuses + [
            "",
            "Run akasha help <command> for one command, and akasha help ask for the input of each question."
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
        
        if usage.name == "ask" {
            lines += ["", "Questions, each with its input and what its answer holds:"]
            for (name, type) in QuestionAsker.questions {
                lines += ["  \(name)", "    input: \(type.input)", "    answer: \(type.answer)"]
            }
        }
        if usage.name != "help" {
            lines += ["", "Exit statuses:"] + exitStatuses
        }
        
        return lines
    }
    
    private func synopsis(of usage: CommandUsage) -> String {
        "\(usage.name) \(usage.arguments)"
    }
}
