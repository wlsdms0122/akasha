"""Runs the conformance cases against a built `akasha` executable.

Usage: python3 run.py <akasha executable> [<case> ...]

Each case is a folder holding `case.json`: `{"steps": [<step>]}`. The steps run in order on one world that the case
makes with `akasha init`. A step applies a batch file, or asks a question its input file gives, each a path relative
to the case's folder read on standard input:

    {"batch": <path>, "dryRun"?: true, "options"?: [<string>], "status": 0 | 1, "phase"?: <phase>, "ids"?: [<id>],
     "reasons"?: <path>, "impact"?: <path>, "limits_reached"?: [<name>]}
    {"ask": <question>, "input": <path>, "with"?: <path>, "options"?: [<string>], "status": 0 | 1 | 2,
     "phase"?: <phase>, "ids"?: [<id>], "reasons"?: <path>, "answer"?: <path>,
     "limits_reached"?: [<name>]}

`with` is a batch file the question is asked with (`ask --with`). `options` are arguments added after the command's
others, such as `["--limit", "visits=1"]`. `status` is the exit status the step expects. For a refusal, `phase` is the phase
it expects to refuse at, `ids` the `id` of each of its reasons, in their order, and `reasons` a file holding the whole
`reasons` array it expects, compared as JSON values, which tells apart reasons with no `id`, such as a check's.
`impact` is a file holding the impact a batch step expects, that of the accepted batch or of a refusal at the checks
phase, compared as JSON values but for `limits_reached`. `answer` is a file holding the answer the question expects,
compared as JSON values but for `limits_reached`. `limits_reached` is the names of the resource limits some work is
expected to stop at, `[]` where none is expected to be reached; a step without it does not compare it, as which work
stops at which limit is the implementation's. Every command runs with `XDG_CONFIG_HOME` set to an empty folder of the
run's own, so no config file of the user's changes a case. Exits 0 when every step of every case gives what it expects.
"""

import json
import os
import subprocess
import sys
import tempfile


def run_step(executable, world, folder, step, environment):
    """The problems of one step, empty when it gives what it expects."""
    if "ask" in step:
        return run_question(executable, world, folder, step, environment)
    arguments = [executable, "apply", world] + (["--dry-run"] if step.get("dryRun") else []) + step.get("options", [])
    with open(os.path.join(folder, step["batch"]), "rb") as batch:
        result = subprocess.run(arguments, stdin=batch, capture_output=True, env=environment)
    problems = []
    if result.returncode != step["status"]:
        problems.append(f"exit {result.returncode}, expected {step['status']}")
    problems += refusal_problems(result, folder, step) + limits_problems(result, step)
    if "impact" in step and not problems:
        problems += impact_problems(result, folder, step)
    return problems + summary(result.stdout, problems)


def impact_problems(result, folder, step):
    """The problem of a batch step whose impact is not the one its `impact` file holds: the output but its
    `limits_reached` where the batch is accepted, and the refusal's `impact` where it refuses.
    """
    output = json.loads(result.stdout)
    impact = output.get("impact") if "refused" in output else output
    if isinstance(impact, dict):
        impact = {name: value for name, value in impact.items() if name != "limits_reached"}
    with open(os.path.join(folder, step["impact"]), encoding="utf-8") as expected:
        if impact != json.load(expected):
            return [f"impact differs from {step['impact']}"]
    return []


def limits_problems(result, step):
    """The problem of an output whose `limits_reached` is not the one the step expects; none where the step does not
    give `limits_reached` or the output is not an object.
    """
    if "limits_reached" not in step:
        return []
    try:
        output = json.loads(result.stdout)
    except ValueError:
        return []
    if not isinstance(output, dict):
        return []
    reached = output.get("limits_reached", [])
    if reached != step["limits_reached"]:
        return [f"limits_reached {json.dumps(reached)}, expected {json.dumps(step['limits_reached'])}"]
    return []


def refusal_problems(result, folder, step):
    """The problems of a refusal with the `phase`, `ids` and `reasons` the step expects; none where the command did not
    refuse.
    """
    if result.returncode != 1:
        return []
    problems = []
    refused = json.loads(result.stdout)["refused"]
    if "phase" in step and refused["phase"] != step["phase"]:
        problems.append(f"phase {refused['phase']}, expected {step['phase']}")
    ids = [reason.get("id") for reason in refused["reasons"]]
    if "ids" in step and ids != step["ids"]:
        problems.append(f"ids {ids}, expected {step['ids']}")
    if "reasons" in step:
        with open(os.path.join(folder, step["reasons"]), encoding="utf-8") as reasons:
            if refused["reasons"] != json.load(reasons):
                problems.append(f"reasons differ from {step['reasons']}")
    return problems


def run_question(executable, world, folder, step, environment):
    """The problems of one question step, empty when it gives what it expects."""
    arguments = [executable, "ask", world, step["ask"]]
    if "with" in step:
        arguments += ["--with", os.path.join(folder, step["with"])]
    arguments += step.get("options", [])
    with open(os.path.join(folder, step["input"]), "rb") as question:
        result = subprocess.run(arguments, stdin=question, capture_output=True, env=environment)
    problems = []
    if result.returncode != step["status"]:
        problems.append(f"exit {result.returncode}, expected {step['status']}")
    problems += refusal_problems(result, folder, step) + limits_problems(result, step)
    if "answer" in step and not problems:
        with open(os.path.join(folder, step["answer"]), encoding="utf-8") as answer:
            # `limits_reached` is compared on its own, so an answer file holds the answer's other members.
            answered = {name: value for name, value in json.loads(result.stdout).items() if name != "limits_reached"}
            if answered != json.load(answer):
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
    options = "".join(f" {option}" for option in step.get("options", []))
    if "ask" in step:
        return f"ask {step['ask']} {step['input']}" + (f" with {step['with']}" if "with" in step else "") + options
    return step["batch"] + (" (dry run)" if step.get("dryRun") else "") + options


def run_case(executable, folder):
    """The number of steps of the case that do not give what they expect."""
    with open(os.path.join(folder, "case.json"), encoding="utf-8") as file:
        steps = json.load(file)["steps"]
    failed = 0
    with tempfile.TemporaryDirectory() as scratch:
        world = os.path.join(scratch, "world.akasha")
        config = os.path.join(scratch, "config")
        os.mkdir(config)
        environment = dict(os.environ, XDG_CONFIG_HOME=config)
        subprocess.run([executable, "init", world], capture_output=True, check=True, env=environment)
        for step in steps:
            problems = run_step(executable, world, folder, step, environment)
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
