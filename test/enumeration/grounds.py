"""What decides an `open` truth of a place left without its parent, or of one nobody saw.

The places are those of `places.py`, with Bob, who may be at any that stands or at none a record names. Each position
that the grounds of an open truth list has the values given in the histories that have the proposition true, and in
those that have it false, and they are not the same. The positions of the one asked about and of the place it is asked
to be in are listed where they differ.
Each truth is asked twice in one question, in two orders, and answered alike."""

import json

from akasha import HOURS, event, lives, located, person, place, statement, truth
from places import LIVES, NOW, is_left, nesting, placements, stands


def check(akasha, random):
    parents = nesting(random)
    names = list(parents)[:6]
    parents = {name: parents[name] for name in names}
    lifes = {name: random.choice(LIVES) for name in names if random.random() < 0.55}
    standing = [name for name in names if stands(lifes.get(name, [(None, None)]))]
    left = [name for name in standing if is_left(name, parents, standing)]
    if not left or len(left) > 3:
        return

    # For each history, what contains each one, and the position of each that no stay decides.
    histories = []
    for up in placements(parents, standing):
        at = {name: up[name][1] if len(up[name]) > 1 else None for name in left}
        for home in [None] + standing:
            histories.append(({**up, "bob": up.get(home, ())}, {**at, "bob": home}))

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
        records += lives(name, spans, 6)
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
        values = {side: positions(kept, side, lambda history: lies(pair, history), left) for side in (True, False)}
        for side, found in values.items():
            listed = {name: held for name, held in found.items() if held != values[not side][name]}
            given = {}
            for entry in answer.get("grounds", {}).get(str(side).lower(), []):
                given[entry["of"].get("position", entry["of"]).get("entity")] = in_order(entry["values"])
            is_told = all(name in given or name not in listed for name in pair)
            if not is_told or any(listed.get(name) != held for name, held in given.items()):
                yield f"{pair[0]} in {pair[1]} is {side} by {given}, not {listed}, in {shown}"


def positions(histories, side, holds, left):
    """The positions each one has in the histories where the proposition has the truth."""
    held = [at for up, at in histories if holds((up, at)) == side]
    return {name: in_order({at[name] for at in held}) for name in [*left, "bob"]}


def in_order(values):
    return sorted(values, key=json.dumps)
