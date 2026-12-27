"""Small worlds asked of a built `akasha` executable, and the records they are made of."""

import json
import os
import subprocess
import tempfile


class Disagreement(Exception):
    """Two executables that answer one question of one world differently."""


class World:
    """A world of its own that holds `records`, kept in a scratch folder until it is left.

    With `peer`, another executable, a second world is made and asked alike, and a refusal or a truth the two differ in
    raises `Disagreement`."""

    def __init__(self, executable, records, peer=None, seconds=20):
        self.executable = executable
        self.seconds = seconds
        self.peer = None
        self.scratch = tempfile.TemporaryDirectory()
        self.path = os.path.join(self.scratch.name, "world.akasha")
        config = os.path.join(self.scratch.name, "config")
        os.mkdir(config)
        self.environment = dict(os.environ, XDG_CONFIG_HOME=config)
        self.call(["init", self.path], {})
        self.peer = World(peer, [], seconds=seconds) if peer else None
        self.refused = self.apply(records)[0] if records else None

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.scratch.cleanup()
        if self.peer:
            self.peer.scratch.cleanup()

    def apply(self, records):
        """The refusal of the batch that puts the records, `None` where it is accepted, and its impact."""
        batch = {"rationale": "enumeration", "ops": [{"op": "put", "record": record} for record in records]}
        output = self.call(["apply", self.path], batch)
        refused = output.get("refused")
        if self.peer and bool(self.peer.apply(records)[0]) != bool(refused):
            raise Disagreement(f"{'refused' if refused else 'accepted'} by this executable alone: {records}")
        return refused, output

    def ask(self, question, value):
        return self.call(["ask", self.path, question], value)

    def truths(self, propositions, branch=None):
        """The truth of each proposition, in their order."""
        items = [{"label": str(index), "proposition": held} for index, held in enumerate(propositions)]
        answer = self.ask("truth", {"items": items, **({"branch": branch} if branch else {})})
        truths = [item["truth"] for item in answer["items"]]
        others = self.peer.truths(propositions, branch) if self.peer else truths
        for held, truth, other in zip(propositions, truths, others):
            if truth != other and "undecided" not in (truth, other):
                raise Disagreement(f"{held} in {branch} is {truth}, and {other} by the peer")
        return truths

    def call(self, arguments, value):
        """What the command writes. One that crashes, cannot run or takes over `seconds` raises."""
        result = subprocess.run(
            [self.executable] + arguments,
            input=json.dumps(value),
            capture_output=True,
            text=True,
            timeout=self.seconds,
            env=self.environment,
        )
        if result.returncode not in (0, 1) or (result.returncode and not result.stdout):
            raise RuntimeError(f"akasha {arguments[0]} exits {result.returncode}: {result.stderr[:300]}")
        return json.loads(result.stdout) if result.stdout.strip() else {}


# Days of 24 hours, so that what happens at one instant and what happens on one day are told apart.
HOURS = {
    "type": "calendar",
    "id": "cal",
    "units": [{"name": "day"}, {"name": "hour", "per": 24, "first": 0}],
}


def person(id):
    return {"type": "entity", "id": id, "kind": "person"}


def place(id, within=None):
    return {"type": "entity", "id": id, "kind": "place", **({"within": within} if within else {})}


def route(id, a, b, days):
    return {"type": "route", "id": id, "a": a, "b": b, "travel": {"day": days}}


def statement(id, holds, **more):
    return {"type": "statement", "id": id, "holds": holds, **more}


def event(id, day, hour=12, hours=0, **more):
    """An event that starts at an hour of a day and lasts so many hours, 0 for one instant."""
    time = {"at": {"day": day, "hour": hour}}
    return {"type": "event", "id": id, "summary": id, "time": time, "duration": {"hour": hours}, **more}


def begins(entity, *stops):
    """The effect that starts a stage of the entity: its first, or the one after the stop in the event given."""
    return {"kind": "exists", "entity": entity, **({"from": stops[0]} if stops else {})}


def ends(entity):
    return {"kind": "exists", "entity": entity, "ends": True}


def located(entity, place, event):
    return {"located": {"entity": entity, "place": place, "at": {"event": event, "point": "start"}}}


def lives(entity, spans, hour):
    """The events that begin and end each stage of the entity on the days of `spans`, `None` for a side left open."""
    records = []
    stop = None
    for index, (first, last) in enumerate(spans):
        if first is not None:
            effect = begins(entity, *([stop] if stop else []))
            records.append(event(f"ev_{entity}_begins_{index}", first, hour, effects=[effect]))
        if last is not None:
            stop = f"ev_{entity}_ends_{index}"
            records.append(event(stop, last, hour, effects=[ends(entity)]))
    return records


def truth(values):
    """The truth of what has these values over the histories."""
    return "open" if len(values) > 1 else str(next(iter(values))).lower()
