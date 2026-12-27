"""Asks small random worlds of a built `akasha` executable, and holds the answers to what is known without it.

Usage: python3 run.py <akasha executable> [<topic> ...] [--first <seed>] [--count <n>] [--jobs <n>]
       [--peer <akasha executable>] [--seconds <n>]

A topic is a file beside this one with a function `check(akasha, random)`: it makes one world from the random numbers
and yields a line for each answer that differs from what holds there. `akasha(records)` is the world the executable
makes of them (`akasha.World`). One seed is one world, so a line names all it takes to see it again: `--first <seed>
--count 1`. Each topic asks `--count` seeds from `--first` on, over `--jobs` processes. A world a command takes over
`--seconds` for is counted as slow and left.

There are three kinds of topics, with no part of the solver in any:

- most work out from the rules of the spec what holds in each history of a small world of one subject, and so know
  every answer about it;
- `crossed` and `adrift` make worlds no one counts, and hold the answers to the laws of `laws.py`. They find answers
  that do not agree with one another, and not those of an engine that is wrong alike everywhere;
- `witness` makes one history first and records what is so in it, by the reading of the rules in `history.py`. It finds
  an engine that is too strict in any crossing of the features, and says nothing of one that leaves too much open.

With `--peer <akasha executable>` every world is made and asked with that build as well, and a refusal or a truth they
differ in is an answer that differs. This finds what the laws do not, where one of the builds is right: the release
before a change for speed, or a build with the readings `DeferredReadings` puts off all asked for from the start
(`asked = containment.loose` in its initializer).

Exits 0 when no answer differs.
"""

import argparse
import concurrent.futures
import functools
import importlib
import os
import random
import subprocess
import sys

# The topics are imported by name, which would leave a folder of byte code in the repository.
sys.dont_write_bytecode = True

from akasha import World

# The files here that are no topic.
SHARED = ("run.py", "akasha.py", "history.py", "laws.py")

TOPICS = [
    name[:-3]
    for name in sorted(os.listdir(os.path.dirname(os.path.abspath(__file__))))
    if name.endswith(".py") and name not in SHARED
]


def run_seed(world, topic, seed):
    """The lines of the answers of one world that differ, `None` for a world left as slow."""
    check = importlib.import_module(topic).check
    try:
        return [str(line) for line in check(world, random.Random(seed))]
    except subprocess.TimeoutExpired:
        return None
    except Exception as error:  # A crash of the executable, or of the topic, is a difference as well.
        return [f"{type(error).__name__}: {error}"]


def main():
    parser = argparse.ArgumentParser(usage=__doc__.split("\n\n")[1].removeprefix("Usage: "))
    parser.add_argument("executable")
    parser.add_argument("topics", nargs="*", metavar="topic")
    parser.add_argument("--first", type=int, default=0)
    parser.add_argument("--count", type=int, default=100)
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--peer")
    parser.add_argument("--seconds", type=float, default=5)
    options = parser.parse_args()
    topics = options.topics or TOPICS
    unknown = [topic for topic in topics if topic not in TOPICS]
    if unknown:
        sys.exit(f"no topic {', '.join(unknown)}; the topics are {', '.join(TOPICS)}")

    peer = os.path.abspath(options.peer) if options.peer else None
    world = functools.partial(World, os.path.abspath(options.executable), peer=peer, seconds=options.seconds)
    seeds = range(options.first, options.first + options.count)
    failed = 0
    with concurrent.futures.ProcessPoolExecutor(options.jobs) as pool:
        for topic in topics:
            differing = 0
            slow = []
            for seed, lines in zip(seeds, pool.map(functools.partial(run_seed, world, topic), seeds)):
                if lines is None:
                    slow.append(seed)
                differing += 1 if lines else 0
                for line in lines or []:
                    print(f"FAIL {topic} {seed}: {line}", flush=True)
            left = f", {len(slow)} slow: {slow}" if slow else ""
            print(f"{topic}: {options.count} worlds, {differing} with an answer that differs{left}", flush=True)
            failed += differing
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
