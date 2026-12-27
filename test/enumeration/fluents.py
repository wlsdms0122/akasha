"""The colour of the hair of one who crosses from one branch to another, as dyes and statements give it.

A history gives her a first hair once, where her line begins: red, black or some other colour. Each dye holds from
its event to the next one, over the crossing too. The first hair also stands in the grounds of each `open` truth it
decides."""

import json

from akasha import HOURS, begins, ends, event, person, statement, truth

LEAVES = 10
# A day of the second life, in her own order, comes after every day of the first.
CROSSED = 100
DYES = ("red", "black")


def check(akasha, random):
    arrives = random.randint(1, 14)
    lives = {"here": days(random, range(1, LEAVES)), "there": days(random, range(arrives + 1, arrives + 8))}
    asked = [("here", random.randint(2, 10))] + [("there", arrives + random.randint(1, 9)) for _ in range(2)]
    asked = [(branch, day, random.choice(["red", "red", "black"])) for branch, day in asked]
    shown = f"arrives {arrives} {lives}"

    records = [HOURS, person("ann"), {"type": "branch", "id": "here"}, {"type": "branch", "id": "there"}]
    records.append(event("ev_leaves", LEAVES, branches=["here"], effects=[ends("ann")]))
    records.append(event("ev_arrives", arrives, branches=["there"], effects=[begins("ann", "ev_leaves")]))
    for branch, life in lives.items():
        for day, what in life:
            id = f"ev_{branch}_{day}"
            made = {"effects": [hair(what) | stage(branch)]} if what in DYES else {}
            records.append(event(id, day, branches=[branch], **made))
            if what not in DYES:
                held = has(branch, id, "red")
                held = held if what == "is red" else {"not": held}
                records.append(statement(f"st_{branch}_{day}", held, branches=[branch]))
    records += [event(f"ev_asked_{index}", day, 3, branches=[branch]) for index, (branch, day, _) in enumerate(asked)]

    line = lives["here"] + [(CROSSED + day, what) for day, what in lives["there"]]
    histories = [first for first in (*DYES, "other") if fits(line, first)]
    # A first hair no record names is given as none.
    named = {what for _, what in line if what in DYES}
    named |= {"red"} if len(named) < len({what for _, what in line}) else set()
    with akasha(records) as world:
        if bool(world.refused) == bool(histories):
            yield f"{'refused' if world.refused else 'accepted'} with first hair {histories} in {shown}"
        if world.refused or not histories:
            return
        for index, (branch, day, colour) in enumerate(asked):
            life = lives["here"] if branch == "here" else line
            now = day - 0.4 + (0 if branch == "here" else CROSSED)
            firsts = {True: set(), False: set()}
            for first in histories:
                firsts[value(life, first, now) == colour].add(first if first in named else None)
            item = {"label": "hair", "proposition": has(branch, f"ev_asked_{index}", colour)}
            answer = world.ask("truth", {"branch": branch, "grounds": True, "items": [item]})["items"][0]
            wanted = truth({side for side, found in firsts.items() if found})
            if answer["truth"] != wanted:
                yield f"{colour} in {branch} on day {day} is {answer['truth']}, not {wanted}, in {shown}"
            elif wanted == "open" and firsts[True] != firsts[False]:
                for side, found in firsts.items():
                    given = initials(answer, side, branch)
                    if given != [("here", sorted(found, key=json.dumps))]:
                        yield f"{colour} in {branch} on day {day} has first hair {given}, not {found}, in {shown}"


def days(random, life):
    kinds = [*DYES, "is red", "is red", "is not", "is not"]
    return [(day, random.choice(kinds)) for day in sorted(random.sample(list(life), random.choice([0, 1, 1, 2])))]


def stage(branch):
    return {"stage": "ev_arrives"} if branch == "there" else {}


def hair(colour):
    return {"kind": "attribute", "entity": "ann", "key": "hair", "value": colour}


def has(branch, id, colour):
    return {"fluent": hair(colour), "at": {"event": id, "point": "start"}, **stage(branch)}


def value(line, first, now):
    return ([first] + [what for day, what in line if day <= now and what in DYES])[-1]


def fits(line, first):
    said = [(day, what) for day, what in line if what not in DYES]
    return all((value(line, first, day) == "red") == (what == "is red") for day, what in said)


def initials(answer, side, branch):
    """The branch and the values of each first value the grounds of one side give."""
    grounds = answer.get("grounds", {}).get(str(side).lower(), [])
    return [(entry["of"].get("branch", branch), entry["values"]) for entry in grounds if "initial" in entry["of"]]
