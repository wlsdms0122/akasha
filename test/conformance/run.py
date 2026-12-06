"""Runs the conformance cases against a built `akasha` executable.

Usage: python3 run.py <akasha executable> [<case> ...]

Each case is a folder holding `case.json`: `{"steps": [<step>]}`. The steps run in order on one world that the case
makes with `akasha init`. A step applies a batch file, or asks a question its input file gives, each a path relative
to the case's folder read on standard input:

    {"batch": <path>, "dryRun"?: true, "status": 0 | 1, "stage"?: <stage>, "ids"?: [<id>], "reasons"?: <path>}
    {"ask": <question>, "input": <path>, "with"?: <path>, "status": 0 | 1, "stage"?: <stage>, "ids"?: [<id>],
     "reasons"?: <path>, "answer"?: <path>}

`with` is a batch file the question is asked with (`ask --with`). `status` is the exit status the step expects. For a
refusal, `stage` is the stage it expects to refuse at, `ids` the `id` of each of its reasons, in their order, and
`reasons` a file holding the whole `reasons` array it expects, compared as JSON values, which tells apart reasons with
no `id`, such as a check's. `answer` is a file holding the answer the question expects, compared as JSON values. Exits
0 when every step of every case gives what it expects.
"""

import json
import os
import subprocess
import sys
import tempfile


def run_step(executable, world, folder, step):
    """The problems of one step, empty when it gives what it expects."""
    if "ask" in step:
        return run_question(executable, world, folder, step)
    arguments = [executable, "apply", world] + (["--dry-run"] if step.get("dryRun") else [])
    with open(os.path.join(folder, step["batch"]), "rb") as batch:
        result = subprocess.run(arguments, stdin=batch, capture_output=True)
    problems = []
    if result.returncode != step["status"]:
        problems.append(f"exit {result.returncode}, expected {step['status']}")
    problems += refusal_problems(result, folder, step)
    return problems + summary(result.stdout, problems)


def refusal_problems(result, folder, step):
    """The problems of a refusal with the `stage`, `ids` and `reasons` the step expects; none where the command did not
    refuse.
    """
    if result.returncode != 1:
        return []
    problems = []
    refused = json.loads(result.stdout)["refused"]
    if "stage" in step and refused["stage"] != step["stage"]:
        problems.append(f"stage {refused['stage']}, expected {step['stage']}")
    ids = [reason.get("id") for reason in refused["reasons"]]
    if "ids" in step and ids != step["ids"]:
        problems.append(f"ids {ids}, expected {step['ids']}")
    if "reasons" in step:
        with open(os.path.join(folder, step["reasons"]), encoding="utf-8") as reasons:
            if refused["reasons"] != json.load(reasons):
                problems.append(f"reasons differ from {step['reasons']}")
    return problems


def run_question(executable, world, folder, step):
    """The problems of one question step, empty when it gives what it expects."""
    arguments = [executable, "ask", world, step["ask"]]
    if "with" in step:
        arguments += ["--with", os.path.join(folder, step["with"])]
    with open(os.path.join(folder, step["input"]), "rb") as question:
        result = subprocess.run(arguments, stdin=question, capture_output=True)
    problems = []
    if result.returncode != step["status"]:
        problems.append(f"exit {result.returncode}, expected {step['status']}")
    problems += refusal_problems(result, folder, step)
    if "answer" in step and not problems:
        with open(os.path.join(folder, step["answer"]), encoding="utf-8") as answer:
            if json.loads(result.stdout) != json.load(answer):
                problems.append(f"answer differs from {step['answer']}")
    return problems + summary(result.stdout, problems)


def summary(output, problems):
    """The start of the command's output, where a step has problems."""
    if not problems:
        return []
    text = output.decode("utf-8", "replace")
    return ["output: " + " ".join(text.split())[:400]]


def name(step):
    """How a step is named in the runner's output."""
    if "ask" in step:
        return f"ask {step['ask']} {step['input']}" + (f" with {step['with']}" if "with" in step else "")
    return step["batch"] + (" (dry run)" if step.get("dryRun") else "")


def run_case(executable, folder):
    """The number of steps of the case that do not give what they expect."""
    with open(os.path.join(folder, "case.json"), encoding="utf-8") as file:
        steps = json.load(file)["steps"]
    failed = 0
    with tempfile.TemporaryDirectory() as scratch:
        world = os.path.join(scratch, "world.akasha")
        subprocess.run([executable, "init", world], capture_output=True, check=True)
        for step in steps:
            problems = run_step(executable, world, folder, step)
            mark = "ok  " if not problems else "FAIL"
            print(f"{mark} {os.path.basename(folder)}: {name(step)}")
            for problem in problems:
                print(f"       {problem}")
            failed += 1 if problems else 0
    return failed


def main():
    if len(sys.argv) < 2:
        sys.exit("usage: run.py <akasha executable> [<case> ...]")
    executable = os.path.abspath(sys.argv[1])
    root = os.path.dirname(os.path.abspath(__file__))
    names = sys.argv[2:] or sorted(
        name for name in os.listdir(root) if os.path.isfile(os.path.join(root, name, "case.json"))
    )
    failed = sum(run_case(executable, os.path.join(root, name)) for name in names)
    print(f"{len(names)} cases, {failed} failing steps")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
