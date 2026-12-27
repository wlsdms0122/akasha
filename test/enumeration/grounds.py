"""What decides an `open` truth of a place left without its parent, or of one nobody saw.

The places are those of `places.py`, with Bob, who may be at any that stands or at none a record names. Some begin or end
at no recorded time, and Bob may, so that some histories have them now and others do not. A place has a position where it
stands and its parent does not, and Bob where he lives. Each position that the grounds of an open truth list has the
values it has in the histories that have the proposition true and it a position, and in those that have it false, none
where it has a position in none of these, and they are not the same. The positions of the one asked about and of the
place it is asked to be in are listed where they differ.
Each truth is asked twice in one question, in two orders, and answered alike."""

import itertools
import json

from akasha import HOURS, begins, ends, event, lives, located, person, place, statement, truth
from places import LIVES, NOW, is_left, nesting, placements, stands

# The lives of which one stage may hold now and may not: `UNDATED` for a side at no recorded time.
UNDATED = "undated"
MAYBE = [
    [(None, UNDATED)],
    [(None, UNDATED)],
    [(UNDATED, None)],
    [(UNDATED, UNDATED)],
    [(8, UNDATED)],
    [(UNDATED, 15)],
    [(None, 5), (UNDATED, None)],
    [(None, 5), (8, UNDATED)],
]


def check(akasha, random):
    parents = nesting(random)
    names = list(parents)[:6]
    parents = {name: parents[name] for name in names}
    lifes = {name: random.choice(LIVES) for name in names if random.random() < 0.55}
    unsure = random.sample(names, random.choice([0, 1, 1, 2])) + ["bob"] * (random.random() < 0.2)
    lifes.update((name, random.choice(MAYBE)) for name in unsure)

    # For each history, what contains each one, and the position of each that has one no stay decides.
    histories = []
    for now in itertools.product([True, False], repeat=len(unsure)):
        is_there = dict(zip(unsure, now))
        is_there |= {name: stands(lifes.get(name, [(None, None)])) for name in names if name not in unsure}
        standing = [name for name in names if is_there[name]]
        left = [name for name in standing if is_left(name, parents, standing)]
        if len(left) > 3:
            return
        for up in placements(parents, standing):
            at = {name: up[name][1] if len(up[name]) > 1 else None for name in left}
            if not is_there.get("bob", True):
                histories.append((up, at))
                continue
            for home in [None] + standing:
                histories.append(({**up, "bob": up.get(home, ())}, {**at, "bob": home}))
    if not any(name in at for _, at in histories for name in names):
        return

    def lies(pair, history):
        return pair[1] in history[0].get(pair[0], ())

    pairs = [(a, b) for a in names + ["bob"] for b in names if a != b]
    told = random.choice(histories)
    facts = [(pair, lies(pair, told)) for pair in random.sample(pairs, random.choice([0, 1, 1, 2, 3]))]
    kept = [history for history in histories if all(lies(pair, history) == value for pair, value in facts)]
    asked = random.sample(pairs, min(6, len(pairs)))
    asked += asked[::-1]
    shown = f"{parents} {lifes} {facts}"

    records = [HOURS, person("bob"), event("ev_now", NOW)] + [place(name, parent) for name, parent in parents.items()]
    for name, spans in lifes.items():
        records += undated(name, spans) if name in unsure else lives(name, spans, 6)
    for index, (pair, value) in enumerate(facts):
        held = located(*pair, "ev_now")
        records.append(statement(f"st_{index}", held if value else {"not": held}))
    with akasha(records) as world:
        if world.refused:
            yield f"refused by {world.refused} in {shown}"
            return
        items = [{"label": str(index), "proposition": located(*pair, "ev_now")} for index, pair in enumerate(asked)]
        answers = world.ask("truth", {"grounds": True, "items": items})["items"]

    for index, (pair, answer) in enumerate(zip(asked, answers)):
        wanted = truth({lies(pair, history) for history in kept})
        if answer["truth"] != wanted:
            yield f"{pair[0]} in {pair[1]} is {answer['truth']}, not {wanted}, in {shown}"
            continue
        if answer != {**answers[-1 - index], "label": answer["label"]}:
            yield f"{pair[0]} in {pair[1]} is answered two ways in one question, in {shown}"
        if wanted != "open":
            continue
        if "grounds" not in answer:
            yield f"{pair[0]} in {pair[1]} is open with no grounds, in {shown}"
            continue
        values = {side: positions(kept, side, lambda history: lies(pair, history)) for side in (True, False)}
        for side, found in values.items():
            other = values[not side]
            listed = {name: found.get(name, []) for name in {**found, **other} if found.get(name) != other.get(name)}
            given = {}
            for entry in answer["grounds"][str(side).lower()]:
                # When an undated life begins or ends, and which stage is meant, may differ on the two sides too.
                if "position" in entry["of"]:
                    given[entry["of"]["position"]["entity"]] = entry["values"]
            is_told = all(name in given or name not in listed for name in pair)
            if not is_told or any(listed.get(name) != held for name, held in given.items()):
                yield f"{pair[0]} in {pair[1]} is {side} by {given}, not {listed}, in {shown}"


def undated(entity, spans):
    """The events of a life as `lives` gives them, those of a side at no recorded time without a time."""
    records = []
    stop = None
    for index, (first, last) in enumerate(spans):
        for day, side in ((first, "begins"), (last, "ends")):
            if day is None:
                continue
            id = f"ev_{entity}_{side}_{index}"
            effects = [begins(entity, *([stop] if stop else [])) if side == "begins" else ends(entity)]
            if day == UNDATED:
                records.append({"type": "event", "id": id, "summary": id, "effects": effects})
            else:
                records.append(event(id, day, 6, effects=effects))
            stop = id if side == "ends" else stop
    return records


def positions(histories, side, holds):
    """The positions each one has in the histories where the proposition has the truth; none for one that has none."""
    held = {}
    for up, at in histories:
        if holds((up, at)) == side:
            for name, position in at.items():
                held.setdefault(name, set()).add(position)
    return {name: in_order(found) for name, found in held.items()}


def in_order(values):
    return sorted(values, key=json.dumps)
