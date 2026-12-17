#!/usr/bin/env python3
"""Checks the package's Swift style roughly, by reading the text, not parsing it.

    python3 lint.py <target folder> ...

Each folder is a target's (`Sources/<Target>` or `Tests/<Target>`). A finding is a line `path:line rule message`; a
count per rule follows, and the exit status is 1 where any. A warning is a line `path:line warning rule message`; it
has its own counts and does not change the exit status. The rules:

  folders         A folder is a group, which holds folders alone, or a module, which holds files and at most `Model/`,
                  with at most `Model/Extension/` in it. A target's root is either. `Extension/` is in a `Model/` alone,
                  and a source `Model/` in a module alone (a test one mirrors it).
  cycles          Sibling modules of a group do not name each other's types in a cycle, of two or more. A type is a
                  top-level one a module declares, not private; a reference is its name outside comments and strings,
                  but for a name a file declares as an `associatedtype`.
  one-type        A file declares one top-level type and is named after it. A file `{Type}+{Feature}.swift` declares
                  none and extends `Type`; a file that extends another type alone is named so.
  marks           The MARKs of a type are among Property, Initializer, Lifecycle, Test (in tests), Public, Private, in
                  that order, each once. A protocol and a static namespace enum (no case, static members) have none.
                  Any other top-level type has Property, Initializer, Public and Private, empty ones kept, and Test
                  where it holds a `@Test`. An empty MARK is followed by the next at once; one with content has a
                  blank line after it.
  case-let        A pattern binds with `case let .x(a)`, not `case .x(let a)`.
  line            A line is at most 120 characters.
  header          A file starts with `//`, `//  <File>.swift`, `//  <Target>`.
  prose           No em dash and no section sign.
  spec-cite       No comment or string names a spec (`AKASHA-<n>`): the code is the whole program, not the
                  implementation of one spec, and what a spec states is neither pointed to nor restated.
  trailing-comma  No comma before a closing bracket or parenthesis.
  semicolon       No semicolon in code.
  names           No abbreviation in a declared name: a word of ABBREVIATIONS in a type, function, parameter, property,
                  local or case, split at case changes, digits and `_`; and no single-letter name. `db`, `id` and
                  `sut` are words.
  blank           A blank line holds as many spaces as the braces around it are deep, four each, and none at the top;
                  a line inside a multi-line string is its text.
  tests           In tests, a type holding a `@Test` is named `<Subject>Tests`. A `@Test` gives one line as a string,
                  its function is not named `test...`, and its body calls the subject `sut` and has `// Given`,
                  `// When` and `// Then`.
  doc-comment     A run of lines that are a comment alone is `///` where it documents a declaration after it (past
                  its attributes): a type, member, case or alias of a type's body or of the top. It is `//` elsewhere.

The warnings, on what a comment says:

  comment-long    A run of six or more lines that are each a comment alone, MARKs and the header aside.
  comment-history A comment that holds a date or says what the code was (`previously`, `formerly`, `used to`).

    python3 lint.py --fixture

checks the lint itself: it lints `fixture/Sources/Fixture` and `fixture/Tests/FixtureTests` and compares the findings
with `fixture/expected.txt`.
"""
import collections
import os
import re
import sys

RULES = [
    "folders", "cycles", "one-type", "marks", "case-let", "line", "header", "prose", "trailing-comma", "semicolon",
    "names", "blank", "tests", "doc-comment", "spec-cite"
]
WARNINGS = ["comment-long", "comment-history"]
LONG = 6
SPEC = re.compile(r"\bAKASHA-\d+\b")
HISTORY = re.compile(r"\b\d{4}-\d{2}-\d{2}\b|\b(?:previously|formerly|used to)\b", re.IGNORECASE)
REQUIRED = ["Property", "Initializer", "Public", "Private"]
ABBREVIATIONS = {
    "arg", "args", "attr", "attrs", "btn", "buf", "calc", "cfg", "cnt", "col", "cols", "conf", "ctx", "cur", "curr",
    "desc", "doc", "dst", "elem", "err", "idx", "img", "impl", "len", "mgr", "msg", "num", "obj", "op", "ops", "param",
    "params", "pos", "prev", "ptr", "req", "resp", "src", "stmt", "str", "svc", "tbl", "tmp", "util", "utils", "val"
}
DECLARED = re.compile(
    r"\b(?:let|var|func|struct|class|enum|actor|protocol|typealias|associatedtype|case(?:\s+let)?)\s+`?([A-Za-z_]\w*)"
)
FOR_BINDING = re.compile(r"\bfor\s+(?:case\s+let\s+)?\(?([\w\s,]+?)\)?\s+in\b")
CLOSURE_PARAMETERS = re.compile(r"\{\s*(?:\[[^\]]*\]\s*)?\(?((?:\w+\s*,\s*)*\w+)\)?\s+in\b")
PATTERN_BINDING = re.compile(r"[(,]\s*([a-z_]\w*)\s*(?=[,)])")
PARAMETER = re.compile(r"^\s*(?:(\w+)\s+)?(\w+)\s*:")
WORD = re.compile(r"[A-Z]+(?=[A-Z][a-z])|[A-Z]?[a-z]+|[A-Z]+|\d+")
SIGNATURE = re.compile(
    r"^\s*(?:@[\w.]+(?:\([^()]*\))?\s+|(?:public|private|fileprivate|internal|open|final|static|class|"
    r"mutating|consuming|borrowing|nonisolated|override|convenience|required)\s+)*"
    r"(?:func\s+\w+|init\??|subscript)\s*(?:<[^>]*>)?\("
)
TEST_ATTRIBUTE = re.compile(r"^\s*@Test\b(.*)")
FUNCTION_NAME = re.compile(r"\bfunc\s+(\w+)")
MARKS = ["Property", "Initializer", "Lifecycle", "Test", "Public", "Private"]
LIMIT = 120
MODIFIER = r"(?:@[\w.]+(?:\([^()]*\))?\s+|(?:public|private|fileprivate|internal|open|final|indirect|package|" \
    r"nonisolated|sealed|mutating|nonmutating|override|convenience|required|lazy|weak|unowned|dynamic|prefix|" \
    r"postfix|infix)(?:\(set\))?\s+)*"
DECLARATION = re.compile(
    r"^\s*" + MODIFIER + r"(struct|class|enum|actor|protocol|extension)\s+(?!func\b|var\b|let\b|subscript\b|init\b)"
    r"([A-Za-z_][\w.]*)"
)
ALIAS = re.compile(r"^\s*" + MODIFIER + r"(typealias|associatedtype)\b")
MARK = re.compile(r"^\s*// MARK: - ?(.*?)\s*$")
CASE = re.compile(r"^\s*(?:indirect\s+)?case\b")
MEMBER = re.compile(r"^\s*" + MODIFIER + r"(?:(static|class)\s+)?" + MODIFIER + r"(func|var|let|init|subscript)\b")
NAME = re.compile(r"\b[A-Z]\w*\b")
CASE_LET = re.compile(r"\bcase\s+[\w.]*\.\w+\s*\([^)]*\b(?:let|var)\s+\w")
TRAILING = re.compile(r",(\s*)[\])]")
QUOTE = re.compile(r'(#*)("""|")')


class Source:
    """A Swift file read once: its lines, its code with comments and strings blanked, and its types."""

    def __init__(self, path, target):
        self.path = path
        self.target = target
        self.name = os.path.basename(path)[:-len(".swift")]
        with open(path, encoding="utf-8") as file:
            self.text = file.read()
        self.lines = self.text.split("\n")
        self.code = blank(self.text)
        self.code_lines = self.code.split("\n")
        self.types = []
        self.owner = []
        self.read_types()

    def read_types(self):
        """Each declared type with its kind, name, line, nesting and body's lines; `owner` names, per line, the
        innermost type whose body the line starts in, or None in a function or at the top."""
        stack, pending = [], None
        for number, line in enumerate(self.code_lines, 1):
            top = stack[-1] if stack else None
            self.owner.append(top if isinstance(top, dict) else None)
            match = DECLARATION.match(line)
            if match and (not stack or isinstance(top, dict)):
                pending = {
                    "kind": match.group(1),
                    "name": match.group(2),
                    "line": number,
                    "top": not stack,
                    "private": "private" in line[:match.start(1)],
                    "lines": [],
                }
                self.types.append(pending)
            for character in line:
                if character == "{":
                    stack.append(pending or "block")
                    pending = None
                elif character == "}" and stack:
                    stack.pop()
            if isinstance(top, dict):
                top["lines"].append(number)


def blank(text):
    """`text` with each comment as spaces and each string as quotes, its lines kept. An interpolation is a string's."""
    out, index, size = [], 0, len(text)
    while index < size:
        opening = QUOTE.match(text, index)
        if text.startswith("//", index):
            end = text.find("\n", index)
            end = size if end < 0 else end
        elif text.startswith("/*", index):
            end = text.find("*/", index + 2)
            end = size if end < 0 else end + 2
        elif opening:
            hashes, quote = opening.group(1), opening.group(2)
            close = quote + hashes
            end = opening.end()
            while end < size and not text.startswith(close, end):
                if quote == '"' and text[end] == "\n":
                    break
                if text.startswith("\\" + hashes + "(", end):
                    end, depth = end + len(hashes) + 2, 1
                    while end < size and depth:
                        depth += {"(": 1, ")": -1}.get(text[end], 0)
                        end += 1
                elif text.startswith("\\" + hashes, end):
                    end += len(hashes) + 2
                else:
                    end += 1
            end += len(close) if text.startswith(close, end) else 0
        else:
            out.append(text[index])
            index += 1
            continue
        out.append(re.sub(r"[^\n]", '"' if opening else " ", text[index:end]))
        index = end
    return "".join(out)


def swift_files(folder):
    for path, folders, names in os.walk(folder):
        folders.sort()
        for name in sorted(names):
            if name.endswith(".swift"):
                yield os.path.join(path, name)


def check_folders(root, test):
    found = []
    for path, folders, names in os.walk(root):
        folders.sort()
        files = [name for name in names if name.endswith(".swift")]
        relative = os.path.relpath(path, root)
        parts = relative.split(os.sep)
        here = os.path.join(path, sorted(files)[0] if files else "")
        modules = [folder for folder in folders if any(swift_files(os.path.join(path, folder)))]
        if parts[-1] == "Extension" and (len(parts) < 2 or parts[-2] != "Model"):
            found.append((here, 1, "folders", f"{relative}: an Extension/ outside a Model/"))
        if not test and parts[-1] == "Model" and relative != "." and not any(
            name.endswith(".swift") for name in os.listdir(os.path.dirname(path))
        ):
            found.append((path, 1, "folders", f"{relative}: a Model/ beside no file of a module"))
        if not files:
            continue
        if parts[-1] == "Extension" and len(parts) > 1 and parts[-2] == "Model":
            allowed = []
        elif parts[-1] == "Model":
            allowed = ["Extension"]
        else:
            allowed = ["Model"]
        extra = sorted(set(modules) - set(allowed))
        if extra:
            found.append((here, 1, "folders", f"{relative}: holds files beside {', '.join(extra)}/"))
    return found


def components(edges):
    """The strongly connected components of more than one node, each sorted."""
    index, low, stack, stacked, found = {}, {}, [], set(), []

    def visit(node):
        index[node] = low[node] = len(index)
        stack.append(node)
        stacked.add(node)
        for other in sorted(edges.get(node, ())):
            if other not in index:
                visit(other)
                low[node] = min(low[node], low[other])
            elif other in stacked:
                low[node] = min(low[node], index[other])
        if low[node] == index[node]:
            component = []
            while True:
                other = stack.pop()
                stacked.discard(other)
                component.append(other)
                if other == node:
                    break
            if len(component) > 1:
                found.append(sorted(component))

    for node in sorted(edges):
        if node not in index:
            visit(node)
    return sorted(found)


def check_cycles(root, sources):
    found = []
    for group, folders, names in os.walk(root):
        if any(name.endswith(".swift") for name in names) or len(folders) < 2:
            continue

        def module(source):
            return os.path.relpath(source.path, group).split(os.sep)[0]

        inside = [source for source in sources if source.path.startswith(group + os.sep)]
        owner = {
            kind["name"]: module(source)
            for source in inside
            for kind in source.types
            if kind["top"] and kind["kind"] != "extension" and not kind["private"]
        }
        uses = collections.defaultdict(dict)
        for source in inside:
            own = module(source)
            # A protocol's associated type is its own name, even where a type elsewhere shares it.
            local = set(re.findall(r"\bassociatedtype\s+(\w+)", source.code))
            for number, line in enumerate(source.code_lines, 1):
                for name in NAME.findall(line):
                    other = owner.get(name)
                    if other and other != own and name not in local:
                        edge = uses[own].setdefault(other, {"names": set(), "at": (source.path, number)})
                        edge["names"].add(name)
        for component in components(uses):
            members = ", ".join(component)
            for first in component:
                for second in component:
                    edge = uses[first].get(second)
                    if edge:
                        named = ", ".join(sorted(edge["names"]))
                        message = f"{first} names {named} of {second}, in the cycle {members}"
                        found.append((*edge["at"], "cycles", message))
    return found


def check_one_type(source):
    found = []
    top = [kind for kind in source.types if kind["top"]]
    declared = [kind for kind in top if kind["kind"] != "extension"]
    extended = [kind for kind in top if kind["kind"] == "extension"]
    if "+" in source.name:
        base = source.name.split("+")[0]
        for kind in declared:
            found.append((source.path, kind["line"], "one-type", f"{kind['name']} declared in an extension file"))
        for kind in extended:
            if kind["name"] != base and not kind["name"].startswith(base + "."):
                found.append((source.path, kind["line"], "one-type", f"extends {kind['name']}, not {base}"))
        return found
    for kind in declared[1:]:
        found.append((source.path, kind["line"], "one-type", f"{kind['name']} beside {declared[0]['name']}"))
    if declared and declared[0]["name"] != source.name:
        kind = declared[0]
        found.append((source.path, kind["line"], "one-type", f"{kind['name']} in a file named {source.name}"))
    names = {kind["name"] for kind in declared}
    for kind in extended:
        if kind["name"].split(".")[0] not in names:
            found.append((source.path, kind["line"], "one-type", f"extends {kind['name']} in a plain file"))
    return found


def check_marks(source, test):
    found = []
    order = MARKS if test else [mark for mark in MARKS if mark != "Test"]
    for kind in source.types:
        marks = []
        for number in kind["lines"]:
            if source.owner[number - 1] is not kind:
                continue
            match = MARK.match(source.lines[number - 1])
            if match:
                marks.append((number, match.group(1)))
        members = [source.code_lines[number - 1] for number in kind["lines"] if source.owner[number - 1] is kind]
        cases = any(CASE.match(line) for line in members)
        statics = [MEMBER.match(line) for line in members if MEMBER.match(line)]
        bare = kind["kind"] == "protocol" or kind["kind"] == "enum" and not cases and all(
            match.group(1) for match in statics
        )
        if bare and marks:
            what = "protocol" if kind["kind"] == "protocol" else "static namespace enum"
            found.append((source.path, marks[0][0], "marks", f"a MARK in the {what} {kind['name']}"))
            continue
        if bare or kind["kind"] == "extension":
            continue
        if kind["top"]:
            held = {name for _, name in marks}
            tested = any(TEST_ATTRIBUTE.match(source.code_lines[number - 1]) for number in kind["lines"])
            for name in REQUIRED[:2] + (["Test"] if tested else []) + REQUIRED[2:]:
                if name not in held:
                    found.append((source.path, kind["line"], "marks", f"{kind['name']} lacks MARK `{name}`"))
        for (number, name), (following, _) in zip(marks, marks[1:]):
            between = source.lines[number:following - 1]
            if between and not any(line.strip() for line in between):
                found.append((source.path, number, "marks", f"empty MARK `{name}` and the next apart"))
            elif between and between[-1].strip():
                found.append((source.path, number, "marks", f"MARK `{name}` without a blank line after its content"))
        last = -1
        for number, name in marks:
            if name not in order:
                found.append((source.path, number, "marks", f"MARK `{name}` is none of {', '.join(order)}"))
                continue
            if order.index(name) <= last:
                found.append((source.path, number, "marks", f"MARK `{name}` after `{order[last]}` in {kind['name']}"))
            last = max(last, order.index(name))
    return found


def check_lines(source):
    found = []
    header = ["//", f"//  {source.name}.swift", f"//  {source.target}"]
    if source.lines[:3] != header:
        found.append((source.path, 1, "header", f"does not start with the header of {source.name}.swift"))
    for number, (line, code) in enumerate(zip(source.lines, source.code_lines), 1):
        if len(line) > LIMIT:
            found.append((source.path, number, "line", f"{len(line)} characters"))
        if "—" in line or "§" in line:
            found.append((source.path, number, "prose", "an em dash or a section sign"))
        if CASE_LET.search(code):
            found.append((source.path, number, "case-let", "binds inside the pattern; write `case let .x(a)`"))
        if ";" in code:
            found.append((source.path, number, "semicolon", "a semicolon"))
    for match in TRAILING.finditer(source.code):
        number = source.code.count("\n", 0, match.start()) + 1
        found.append((source.path, number, "trailing-comma", "a trailing comma"))
    return found


def comment(line, code):
    """The comment `line` ends with, from its `//`, or None."""
    index = line.find("//")
    while index >= 0 and code[index] != " ":
        index = line.find("//", index + 1)
    return None if index < 0 else line[index:]


def check_comments(source):
    """The comment rules over each run of lines that are a comment alone, MARKs and the header aside, and over each
    comment for `comment-history`, and over each line for `spec-cite`."""
    found, run, depth, tops = [], [], 0, []
    for code in source.code_lines:
        tops.append(depth == 0)
        depth += code.count("{") - code.count("}")
    for number, (line, code) in enumerate(zip(source.lines, source.code_lines), 1):
        text = comment(line, code)
        if SPEC.search(line):
            found.append((source.path, number, "spec-cite", "names a spec; say what the code does in its own terms"))
        if text and HISTORY.search(text):
            found.append((source.path, number, "comment-history", "a date or what the code was; history belongs to "
                          "the commit"))
        if text is not None and not code.strip() and number > 4 and not MARK.match(line):
            run.append(number)
        elif run:
            found += check_run(source, run, number, tops)
            run = []
    return found


def check_run(source, run, after, tops):
    """A run of comment lines ending before line `after`: `///` where it documents the declaration after it, past
    attributes, and `//` elsewhere."""
    while after <= len(source.lines) and source.code_lines[after - 1].strip().startswith("@"):
        after += 1
    code = source.code_lines[after - 1] if after <= len(source.lines) else ""
    declared = any(pattern.match(code) for pattern in (DECLARATION, MEMBER, CASE, ALIAS))
    documents = declared and (tops[after - 1] or isinstance(source.owner[after - 1], dict))
    found = []
    if len(run) >= LONG:
        found.append((source.path, run[0], "comment-long", f"a comment of {len(run)} lines; a comment says why, what "
                      "the code does is in its names and structure, and what a spec states is not restated"))
    doc = [source.lines[number - 1].lstrip().startswith("///") for number in run]
    if documents and not all(doc):
        found.append((source.path, run[0], "doc-comment", "documents a declaration with `//`; write `///`"))
    if not documents and any(doc):
        found.append((source.path, run[0], "doc-comment", "a `///` that documents no declaration; write `//`"))
    return found


def words(name):
    return [word.lower() for word in WORD.findall(name)]


def parameter_names(source, number):
    """The labels and names of the parameters of the signature starting on line `number`, which may run on."""
    text, depth, started = "", 0, False
    for code in source.code_lines[number - 1:]:
        for character in code[code.index("(") if not started else 0:]:
            started = True
            depth += {"(": 1, ")": -1}.get(character, 0)
            text += character
            if depth == 0:
                break
        if started and depth == 0:
            break
        text += " "
    parts, depth, current = [], 0, ""
    for character in text[1:-1]:
        depth += {"(": 1, "[": 1, "<": 1, ")": -1, "]": -1, ">": -1}.get(character, 0)
        if character == "," and depth == 0:
            parts.append(current)
            current = ""
        else:
            current += character
    parts.append(current)
    names = []
    for part in parts:
        match = PARAMETER.match(part)
        if match:
            names += [name for name in match.groups() if name and name != "_"]
    return names


def check_names(source):
    found = []
    for number, code in enumerate(source.code_lines, 1):
        names = DECLARED.findall(code)
        for match in FOR_BINDING.finditer(code):
            names += [name.strip() for name in match.group(1).split(",")]
        for match in CLOSURE_PARAMETERS.finditer(code):
            names += [name.strip() for name in match.group(1).split(",")]
        if re.search(r"\bcase\s+let\b", code):
            names += PATTERN_BINDING.findall(code)
        if SIGNATURE.match(code):
            names += parameter_names(source, number)
        for name in dict.fromkeys(names):
            if name in ("_", "self") or not name:
                continue
            if len(name) == 1:
                found.append((source.path, number, "names", f"the single-letter name `{name}`"))
            abbreviated = [word for word in words(name) if word in ABBREVIATIONS]
            if abbreviated:
                found.append((source.path, number, "names", f"`{name}` abbreviates {', '.join(abbreviated)}"))
    return found


def check_blank(source):
    found, depth, inside = [], 0, False
    for number, (line, code) in enumerate(zip(source.lines, source.code_lines), 1):
        if not line.strip() and not inside:
            expected = " " * 4 * depth
            if line != expected:
                found.append((source.path, number, "blank", f"a blank line of {len(line)} spaces, not {len(expected)}"))
        depth += code.count("{") - code.count("}")
        inside ^= line.count('"""') % 2 == 1
    return found


def body(source, number):
    """The numbers of the lines of the body of the function declared from line `number` on."""
    lines, depth, opened = [], 0, False
    for index in range(number - 1, len(source.code_lines)):
        code = source.code_lines[index]
        lines.append(index + 1)
        depth += code.count("{") - code.count("}")
        opened = opened or "{" in code
        if opened and depth <= 0:
            break
    return lines


def check_tests(source):
    found = []
    for kind in source.types:
        tested = any(TEST_ATTRIBUTE.match(source.code_lines[number - 1]) for number in kind["lines"])
        if kind["top"] and tested and not kind["name"].endswith("Tests"):
            found.append((source.path, kind["line"], "tests", f"{kind['name']} holds tests and is not named <Subject>Tests"))
    for number, line in enumerate(source.lines, 1):
        if not TEST_ATTRIBUTE.match(source.code_lines[number - 1]):
            continue
        if not re.match(r'^\s*@Test\("', line):
            found.append((source.path, number, "tests", "a @Test without its line as a string"))
        declaration = next(
            (index for index in range(number, len(source.code_lines) + 1)
             if FUNCTION_NAME.search(source.code_lines[index - 1])),
            None
        )
        if declaration is None:
            continue
        name = FUNCTION_NAME.search(source.code_lines[declaration - 1]).group(1)
        if name.startswith("test"):
            found.append((source.path, declaration, "tests", f"`{name}` starts with `test`"))
        lines = body(source, declaration)
        comments = {source.lines[index - 1].strip() for index in lines}
        for section in ("// Given", "// When", "// Then"):
            if not any(comment.startswith(section) for comment in comments):
                found.append((source.path, declaration, "tests", f"`{name}` has no `{section}`"))
        if not any(re.search(r"\bsut\b", source.code_lines[index - 1]) for index in lines):
            found.append((source.path, declaration, "tests", f"`{name}` does not call its subject `sut`"))
    return found


def check(root):
    root = os.path.normpath(root)
    target = os.path.basename(root)
    test = os.path.basename(os.path.dirname(root)) == "Tests"
    sources = [Source(path, target) for path in swift_files(root)]
    found = check_folders(root, test) + check_cycles(root, sources)
    for source in sources:
        found += check_one_type(source) + check_marks(source, test) + check_lines(source)
        found += check_names(source) + check_blank(source) + (check_tests(source) if test else [])
        found += check_comments(source)
    return found


def check_fixture():
    """Lints the fixture and compares its findings, paths relative to it, with `fixture/expected.txt`."""
    fixture = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fixture")
    roots = [os.path.join(fixture, "Sources", "Fixture"), os.path.join(fixture, "Tests", "FixtureTests")]
    found = sorted(
        f"{os.path.relpath(path, fixture)}:{line} {rule} {message}"
        for root in roots
        for path, line, rule, message in check(root)
    )
    with open(os.path.join(fixture, "expected.txt"), encoding="utf-8") as file:
        expected = sorted(line for line in file.read().split("\n") if line)
    for line in sorted(set(expected) - set(found)):
        print(f"missing: {line}")
    for line in sorted(set(found) - set(expected)):
        print(f"unexpected: {line}")
    print(f"fixture: {len(found)} found, {len(expected)} expected")
    sys.exit(0 if found == expected else 1)


def main():
    if sys.argv[1:] == ["--fixture"]:
        check_fixture()
    if len(sys.argv) < 2:
        sys.exit("usage: lint.py <target folder> ... | lint.py --fixture")
    checked = [finding for root in sys.argv[1:] for finding in check(root)]
    found = [finding for finding in checked if finding[2] in RULES]
    warned = [finding for finding in checked if finding[2] in WARNINGS]
    for path, line, rule, message in found:
        print(f"{path}:{line} {rule} {message}")
    for path, line, rule, message in warned:
        print(f"{path}:{line} warning {rule} {message}")
    counts = collections.Counter(rule for _, _, rule, _ in checked)
    print(" ".join(f"{rule}={counts[rule]}" for rule in RULES) + f" total={len(found)}")
    print("warnings: " + " ".join(f"{rule}={counts[rule]}" for rule in WARNINGS) + f" total={len(warned)}")
    sys.exit(1 if found else 0)


if __name__ == "__main__":
    main()
