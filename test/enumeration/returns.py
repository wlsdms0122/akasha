"""A person who leaves and comes back, once or more, in one body or several, and what changes as she does.

Every event lasts one instant, so what happens as she leaves and what happens as she arrives have one personal time. At
an instant she reads what counts in the stage read there and in those it continues, and nothing of a later one."""

from akasha import HOURS, begins, ends, event, person, statement


def check(akasha, random):
    count = random.choice([2, 2, 3, 4])
    parents = [None] + [random.choice([index, index, random.randrange(index + 1)]) for index in range(count - 1)]
    crosses = random.random() < 0.4
    branches = [random.choice(["h0", "h1"]) if crosses else None for _ in range(count)]
    # In one course that goes on with world time a stop needs no name for its stage.
    goes_on = not crosses and parents[1:] == list(range(count - 1)) and random.random() < 0.6
    spans = []
    for index in range(count):
        first = 10 * index + 10 if goes_on else random.randrange(1, 60)
        spans.append((first, first + random.randrange(1, 9)))

    def past(stage):
        return ([] if parents[stage] is None else past(parents[stage])) + [stage]

    def lived(stage, day):
        """The personal time of the stage on the day."""
        return sum(last - first for first, last in (spans[one] for one in past(stage)[:-1])) + day - spans[stage][0]

    # What changes, each by its stage and day: her hair, and whether she knows of the fire.
    changes = []
    for stage, (first, last) in enumerate(spans):
        for day in {first, last, random.randrange(first, last + 1)}:
            if random.random() < 0.45:
                kind = random.choice(["red", "red", "grey", "knows", "knows", "forgets"])
                lasts = random.choice([None, None, 0, 1, 3]) if kind in ("red", "knows") else None
                changes.append((stage, day, kind, lasts))
    is_there = [random.random() < 0.5 for _ in spans]

    records = [HOURS, person("ann"), event("ev_fire", 0)]
    if crosses:
        records += [{"type": "branch", "id": id, "summary": id} for id in ("h0", "h1")]
    events = {}
    for stage, (first, last) in enumerate(spans):
        for name, day, effect in (
            ("begins", first, begins("ann", *([] if parents[stage] is None else [f"ev_ends_{parents[stage]}"]))),
            ("ends", last, ends("ann") if goes_on else {**ends("ann"), "stage": "ev_begins_%d" % stage}),
        ):
            events[stage, day, name] = event(f"ev_{name}_{stage}", day, effects=[effect])
        if is_there[stage]:
            events[stage, first, "begins"]["participants"] = [{"entity": "ann"}]
    for index, (stage, day, kind, lasts) in enumerate(changes):
        effect = {
            "red": {"kind": "attribute", "entity": "ann", "key": "hair", "value": "red"},
            "grey": {"kind": "attribute", "entity": "ann", "key": "hair", "value": "grey"},
            "knows": {"kind": "learns", "entity": "ann", "of": "ev_fire"},
            "forgets": {"kind": "learns", "entity": "ann", "of": "ev_fire", "ends": True},
        }[kind]
        effect["stage"] = f"ev_begins_{stage}"
        if lasts is not None:
            effect["lasts"] = {"day": lasts, "hour": 12}
        name = "begins" if day == spans[stage][0] else "ends" if day == spans[stage][1] else f"day_{index}"
        if name.startswith("day"):
            events[stage, day, name] = event(f"ev_{name}", day, effects=[effect])
        else:
            events[stage, day, name]["effects"].append(effect)
    for (stage, _, _), made in events.items():
        records += [{**made, **({"branches": [branches[stage]]} if crosses else {})}]
        records.append(statement(f"st_{made['id']}", {"precedes": {"a": made["id"], "b": made["id"]}}))
    records.append(statement("st_ev_fire", {"precedes": {"a": "ev_fire", "b": "ev_fire"}}))
    shown = f"{spans} from {parents} in {branches} there {is_there} changes {changes}"

    def hold(starts, stops, stage, day):
        """Whether it holds, `None` before its first change; a length ends half a day off every event."""
        now = lived(stage, day)
        read = [
            (lived(one, on), kind in starts, None if lasts is None else lasts + 0.5)
            for one, on, kind, lasts in changes
            if one in past(stage) and kind in starts + stops
        ]
        marks = [(at, is_start) for at, is_start, _ in read]
        for at, _, length in read:
            if length is not None and not any(at < other <= at + length for other, _, _ in read):
                marks.append((at + length, False))
        marks = [mark for mark in marks if mark[0] <= now]
        last = max((at for at, _ in marks), default=None)
        return all(is_start for at, is_start in marks if at == last) if marks else None

    def answer(what, stage, day):
        if isinstance(what, int):
            # Of an arrival: known from it on where she takes part, and open where she may have come to know it so.
            if is_there[what] and what in past(stage):
                return "true"
            may = any(
                branches[one] == branches[what] and spans[what][0] <= (day if one == stage else spans[one][1])
                for one in past(stage)
            )
            return "open" if may else "false"
        starts, stops = {"red": (["red"], ["grey"]), "fire": (["knows"], ["forgets"])}[what]
        value = hold(starts, stops, stage, day)
        return "open" if value is None else str(value).lower()

    def proposition(what, stage, id):
        at = {"event": id, "point": "start"}
        if what == "red":
            fluent = {"kind": "attribute", "entity": "ann", "key": "hair", "value": "red"}
            return {"fluent": fluent, "stage": f"ev_begins_{stage}", "at": at}
        known = "ev_fire" if what == "fire" else f"ev_begins_{what}"
        return {"knows": {"entity": "ann", "event": known, "stage": f"ev_begins_{stage}", "at": at}}

    asked = [
        (what, stage, day, made["id"])
        for (stage, day, _), made in events.items()
        for what in ["red", "fire", *range(count)]
    ]
    with akasha(records) as world:
        if world.refused:
            yield f"refused: {world.refused} in {shown}"
            return
        for branch in dict.fromkeys(branches):
            held = [item for item in asked if branches[item[1]] == branch]
            truths = world.truths([proposition(what, stage, id) for what, stage, _, id in held], branch)
            for (what, stage, day, id), found in zip(held, truths):
                if found != answer(what, stage, day):
                    yield f"{what} at {id} in {stage} is {found}, not {answer(what, stage, day)}, in {shown}"
        # What is said is accepted exactly where some history has it so.
        what, stage, day, id = random.choice(asked)
        is_said = random.random() < 0.5
        said = proposition(what, stage, id)
        more = {"branches": [branches[stage]]} if crosses else {}
        refused, _ = world.apply([statement("st_said", said if is_said else {"not": said}, **more)])
        if bool(refused) != (answer(what, stage, day) == str(not is_said).lower()):
            yield f"{what} at {id} in {stage} said {is_said} is {'refused' if refused else 'accepted'}, in {shown}"
