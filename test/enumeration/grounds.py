"""What decides an `open` truth of a place left without its parent, or of one nobody saw.

The places are those of `places.py`, with Bob, who may be at any that stands or at none a record names. Some begin or end
at no recorded time, and Bob may, so that some histories have them now and others do not. A place has a position where it
stands and its parent does not, and Bob where he lives. Each position that the grounds of an open truth list has the
values it has in the histories that have the proposition true and it a position, and in those that have it false, none
where it has a position in none of these, and they are not the same. The positions of the one asked about, of the place
it is asked to be in, and of both in what the records say, by a statement or by one who learned it, are listed where
they differ. Some are asked as what a cat knows, of whom nothing is recorded: it may know what is so, and may not.
Each truth is asked twice in one question, in two orders, and answered alike.

Some worlds have two branches and are asked of in one, `here`. The lives are of both, and what is said may be said in
`here` alone, or `there` alone. What is said there counts here only as it leaves out a life both share. Where it leaves
out none, an open truth has the grounds it has where nothing is said there: nothing here reads what that does. It may be
said there of another event at the same instant, and here that something is not so all the hour. Then what is asked of
that hour, and of the other event, is held to this alone."""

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
                histories.append((up, at, now))
                continue
            for home in [None] + standing:
                histories.append(({**up, "bob": up.get(home, ())}, {**at, "bob": home}, now))
    if not any(name in at for _, at, _ in histories for name in names):
        return

    def lies(pair, history):
        return pair[1] in history[0].get(pair[0], ())

    pairs = [(a, b) for a in names + ["bob"] for b in names if a != b]
    told = random.choice(histories)
    facts = [(pair, lies(pair, told)) for pair in random.sample(pairs, random.choice([0, 1, 1, 2, 3]))]
    kept = [history for history in histories if all(lies(pair, history) == value for pair, value in facts)]
    is_parted = random.random() < 0.5
    here = [is_parted and random.random() < 0.4 for _ in facts]
    # The histories of the other branch, and what is said there alone, which is so in one of them that goes with `told`.
    others = [
        history
        for history in histories
        if all(is_here or lies(pair, history) == value for (pair, value), is_here in zip(facts, here))
    ]
    elsewhere = []
    if is_parted:
        there = random.choice([history for history in others if history[2] == told[2]])
        elsewhere = [(pair, lies(pair, there)) for pair in random.sample(pairs, random.choice([1, 1, 2]))]
    others = {now for *history, now in others if all(lies(pair, history) == value for pair, value in elsewhere)}
    is_apart = all(now in others for *_, now in kept)
    kept = [history for history in kept if history[2] in others]
    asked = [(pair, random.random() < 0.25) for pair in random.sample(pairs, min(6, len(pairs)))]
    asked += asked[::-1]
    shown = f"{parents} {lifes} {facts}" + (f" here alone {here} there {elsewhere}" if is_parted else "")

    named = {"ev_now": set(), "ev_same": set()}
    records = [HOURS, person("ann"), person("bob"), person("cat"), event("ev_now", NOW)]
    records += [place(name, parent) for name, parent in parents.items()]
    for name, spans in lifes.items():
        records += undated(name, spans) if name in unsure else lives(name, spans, 6)
    for index, (pair, value) in enumerate(facts):
        is_all_hour = is_parted and not value and random.random() < 0.5
        at = random.choice(["ev_now", "ev_same"]) if is_parted else "ev_now"
        held = all_hour(pair) if is_all_hour else located(*pair, at)
        held = held if value else {"not": held}
        # What is said of the hour says where no one is at the event.
        named[at] |= set() if is_all_hour else {*pair}
        where = {"branches": ["here"]} if here[index] else {}
        if random.random() < 0.7:
            records.append(statement(f"st_{index}", held, **where))
        else:
            learned = {"kind": "learns", "entity": "ann", "that": held}
            records.append(event(f"ev_learned_{index}", NOW + 1 + index, effects=[learned], **where))
    propositions = [asking(*each) for each in asked]
    if is_parted:
        propositions += [all_hour(random.choice(pairs)), located(*random.choice(pairs), "ev_same")]
        records += [{"type": "branch", "id": "here"}, {"type": "branch", "id": "there"}, event("ev_same", NOW)]
        for index, (first, second) in enumerate(itertools.permutations(["ev_now", "ev_same"])):
            records.append(statement(f"st_same_{index}", {"precedes": {"a": first, "b": second}}))
    question = {"grounds": True, **({"branch": "here"} if is_parted else {}), "items": [
        {"label": str(index), "proposition": proposition} for index, proposition in enumerate(propositions)
    ]}
    with akasha(records) as world:
        if world.refused:
            yield f"refused by {world.refused} in {shown}"
            return
        alone = world.ask("truth", question)["items"] if elsewhere and is_apart else None
        refused = world.apply(list(said_there(random, elsewhere)))[0] if elsewhere else None
        if refused:
            yield f"refused by {refused} in {shown}"
            return
        answers = world.ask("truth", question)["items"]
    for before, answer in zip(alone or [], answers, strict=alone is not None):
        # What a true or a false one rests on may be a record of either branch.
        if "open" in (before["truth"], answer["truth"]) and before != answer:
            yield f"what is said there alone changes {before} to {answer} in {shown}"
    answers = answers[:len(asked)]

    for index, ((pair, is_known), answer) in enumerate(zip(asked, answers)):
        sides = {side: [history for history in kept if lies(pair, history) == side] for side in (True, False)}
        if is_known:
            sides[False] = kept
        wanted = truth({side for side, histories in sides.items() if histories})
        said = f"{'the cat knows ' if is_known else ''}{pair[0]} in {pair[1]}"
        if answer["truth"] != wanted:
            yield f"{said} is {answer['truth']}, not {wanted}, in {shown}"
            continue
        if answer != {**answers[-1 - index], "label": answer["label"]}:
            yield f"{said} is answered two ways in one question, in {shown}"
        if wanted != "open":
            continue
        if "grounds" not in answer:
            yield f"{said} is open with no grounds, in {shown}"
            continue
        values = {side: positions(histories) for side, histories in sides.items()}
        for side, found in values.items():
            other = values[not side]
            listed = {name: found.get(name, []) for name in {**found, **other} if found.get(name) != other.get(name)}
            given = {"ev_now": {}, "ev_same": {}}
            for entry in answer["grounds"][str(side).lower()]:
                # When an undated life begins or ends, and which stage is meant, may differ on the two sides too.
                if "position" in entry["of"]:
                    position = entry["of"]["position"]
                    given[position["at"]["event"]][position["entity"]] = entry["values"]
            for at, told in given.items():
                read = named[at] | (set(pair) if at == "ev_now" else set())
                # The other event is at the same instant, so each one is at the same place then.
                if not read & {*listed} <= {*told} or any(listed.get(name) != held for name, held in told.items()):
                    yield f"{said} is {side} by {told} at {at}, not {listed}, in {shown}"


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


def said_there(random, facts):
    """The statements of the other branch alone: the facts, and what Ann and the cat do not know or believe there."""
    for index, (pair, value) in enumerate(facts):
        held = located(*pair, random.choice(["ev_now", "ev_same"]))
        kind = random.choice(["knows", "believes"])
        lacked = {kind: {"entity": random.choice(["ann", "cat"]), "that": held, "at": "ev_now"}}
        yield statement(f"st_there_{index}", held if value else {"not": held}, branches=["there"])
        yield statement(f"st_lacks_{index}", {"not": lacked}, branches=["there"])


def all_hour(pair):
    """That the one is in the other at some instant of the hour of `ev_now`."""
    return {"located": {"entity": pair[0], "place": pair[1], "at": {"at": {"day": NOW, "hour": 12}}}}


def asking(pair, is_known):
    held = located(*pair, "ev_now")
    return {"knows": {"entity": "cat", "that": held, "at": "ev_now"}} if is_known else held


def positions(histories):
    """The positions each one has in the histories; none for one that has none."""
    held = {}
    for _, at, _ in histories:
        for name, position in at.items():
            held.setdefault(name, set()).add(position)
    return {name: in_order(found) for name, found in held.items()}


def in_order(values):
    return sorted(values, key=json.dumps)
