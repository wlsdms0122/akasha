"""The fluents an impact lists, for one who crosses from one branch to another, against the truths asked on both sides.

A batch puts or changes a record of either branch. Her hair, what she knows and what she believes are asked at each
event she takes part in. The impact holds each of these that changed, in whatever branch, where a record of the
world before or of the world after names the fluent of her."""

import json

from akasha import begins, ends, person, statement

LINES = {
    "here": [("ev_a", 3), ("ev_b", 5), ("ev_leaves", 9)],
    "there": [("ev_c", 5), ("ev_d", 7), ("ev_e", 9)],
}
SONG = {"text": "the song", "truth": True}


def check(akasha, random):
    records = [
        {"type": "calendar", "id": "cal", "units": [{"name": "day"}]},
        *({"type": "branch", "id": branch} for branch in LINES),
        person("ann"),
        event("ev_born", 1, branches=["here"], effects=[begins("ann")]),
        event("ev_fall", 2, branches=["here"], public=random.random() < 0.3),
        event("ev_bell", 2),
        event("ev_arrives", 4, branches=["there"], effects=[begins("ann", "ev_leaves")]),
    ]
    records += [happens(random, branch, *when) for branch, line in LINES.items() for when in line]
    records = {record["id"]: record for record in records}

    with akasha(list(records.values())) as world:
        if world.refused:
            return
        truths = answers(world)
        for _ in range(3):
            branch = random.choice(["here", "here", "there"])
            if random.random() < 0.35:
                put = states(random, branch)
            else:
                put = happens(random, branch, *random.choice(LINES[branch]))
            refused, impact = world.apply([put])
            if refused:
                continue
            written = list(records.values()) + [put]
            records[put["id"]] = put
            old, truths = truths, answers(world)

            wanted = {
                key: (old[key], new)
                for key, new in truths.items()
                if old[key] != new and is_named(json.loads(key[2]), written)
            }
            given = {}
            for entry in impact["fluent"]:
                key = entry["branch"], entry["event"], json.dumps(entry["holds"], sort_keys=True)
                given[key] = (entry["old"], entry["new"])
            if given != wanted:
                missing = [key for key in wanted if given.get(key) != wanted[key]]
                extra = [key for key in given if key not in wanted]
                yield f"missing {missing[:2]} extra {extra[:2]} by {put} in {written}"


def event(id, day, **more):
    time = {"at": {"day": day}}
    return {"type": "event", "id": id, "summary": id, "time": time, "duration": {"day": 0}, **more}


def stage(branch):
    return {"stage": "ev_arrives"} if branch == "there" else {}


def hair(colour):
    return {"kind": "attribute", "entity": "ann", "key": "hair", "value": colour}


def happens(random, branch, id, day):
    """An event of hers in the branch, with a dye, a learning, a forgetting or a belief, or with none."""
    effects = [ends("ann")] if id == "ev_leaves" else []
    for _ in range(random.choice([0, 0, 1, 1, 2]) if id != "ev_leaves" else 0):
        known = {"of": random.choice(["ev_fall", "ev_bell"])}
        effect = random.choice(
            [
                hair(random.choice(["red", "black"])),
                {"kind": "learns", "entity": "ann", **known},
                {"kind": "learns", "entity": "ann", **known, "ends": True},
                {"kind": "learns", "entity": "ann", "that": SONG},
                {"kind": "believes", "entity": "ann", "that": SONG},
            ]
        )
        if effect["kind"] not in [other["kind"] for other in effects]:
            effects.append(effect | stage(branch))
    present = [{"entity": "ann", **stage(branch)}]
    return event(id, day, branches=[branch], participants=present, **({"effects": effects} if effects else {}))


def states(random, branch):
    """A statement of the branch that one of what is asked is so there, or is not."""
    held = random.choice(asked(branch, random.choice(LINES[branch])[0], point=True))
    return statement(f"st_{branch}", held if random.random() < 0.6 else {"not": held}, branches=[branch])


def asked(branch, id, point=False):
    """What is asked of her at the event: her hair, what she knows and what she believes."""
    at = {"at": {"event": id, "point": "start"} if point else id}
    own = stage(branch) if point else {}
    knowings = [
        ("knows", {"event": "ev_fall"}),
        ("knows", {"event": "ev_bell"}),
        ("knows", {"that": SONG}),
        ("believes", {"that": SONG}),
    ]
    found = [{"fluent": hair(colour), **at, **own} for colour in ("red", "black")]
    return found + [{form: {"entity": "ann", **known, **at, **own}} for form, known in knowings]


def answers(world):
    """The truth of each thing asked at each event, by branch, event and proposition as an impact writes it."""
    truths = {}
    for branch, line in LINES.items():
        for id, _ in line:
            held = asked(branch, id)
            for proposition, answer in zip(held, world.truths(held, branch)):
                truths[branch, id, json.dumps(proposition, sort_keys=True)] = answer
    return truths


def is_named(proposition, records):
    """Whether a record names the fluent of her: by an effect, by what a statement holds, or by being public."""
    effects = [effect for record in records for effect in record.get("effects", [])]
    stated = [json.dumps(record["holds"], sort_keys=True) for record in records if "holds" in record]
    if "fluent" in proposition:
        fluent = proposition["fluent"]
        is_dyed = any(effect.get("value") == fluent["value"] for effect in effects)
        return is_dyed or any(json.dumps(fluent, sort_keys=True) in text for text in stated)
    (form, known), = ((key, value) for key, value in proposition.items() if key != "at")
    named = json.dumps(known.get("event", SONG), sort_keys=True)
    if any(f'"{form}"' in text and named in text for text in stated):
        return True
    if "event" in known:
        is_public = any(record["id"] == known["event"] and record.get("public") for record in records)
        return is_public or any(effect.get("of") == known["event"] for effect in effects)
    kind = "learns" if form == "knows" else "believes"
    return any(effect["kind"] == kind and "that" in effect for effect in effects)
