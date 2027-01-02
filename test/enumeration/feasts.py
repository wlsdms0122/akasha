"""Who took part in an event with others than those it lists, where the world has two branches.

Bob is at a feast, or at two at one instant, only where he is at its place then, in every branch it holds in: a feast is
one event in each, and he may be there in another of his stages. In each branch he is where the histories there have him at that instant, and at whatever places in
the rest of its hour. He may be born, die, or die and come back, in one branch or in both, on a day before the feast or
after it. What is said, by a statement or by what Ann learned, is said in one branch or in both.

What a statement says of who took part in a feast of both branches, in whatever stage, it may say in either: the answers
are the same, and so is what decides an open one."""

import itertools

from akasha import HOURS, begins, ends, event, located, person, place, statement, truth

BRANCHES = ["here", "there"]
DAY = 12
HOUR = {"at": {"day": DAY, "hour": 12}}
# What contains one who is at the place, `None` for a place no record names.
AROUND = {None: set(), "hall": {"hall"}, "room": {"hall", "room"}, "yard": {"yard"}}


def check(akasha, random):
    feasts = {
        id: (random.choice([None, "hall", "hall", "room", "yard"]), random.choice([BRANCHES, BRANCHES, ["here"]]))
        for id in ["ev_feast", "ev_dance"][: random.choice([1, 2])]
    }
    lived, stages = life(random)
    histories = [
        (dict(zip(BRANCHES, stays)), dict(zip(feasts, took)))
        for stays in itertools.product(*(list(whereabouts(stages[branch] is not None)) for branch in BRANCHES))
        # As a guest or as the host, or not at all.
        for took in itertools.product([None, "guest", "host"], repeat=len(feasts))
        if all(role is None or may_come(feasts[id], stages, stays) for id, role in zip(feasts, took))
    ]

    def holds(form, view, history):
        """Whether the proposition of the form is so in the branch."""
        kind, name, what = form
        (at, seen), took = history[0][view], history[1]
        if kind == "at":
            return name in AROUND[at]
        if kind == "hour":
            return name in seen
        is_there = view in feasts[name][1] and took[name] is not None
        return is_there and (what != "host" or took[name] == "host") and (what != "again" or stages[view] == "again")

    forms = [(kind, name, None) for kind in ("at", "hour") for name in ("hall", "room", "yard")]
    forms += [("did", id, what) for id in feasts for what in (None, None, "host", "again")]
    if not any("ev_again" == record["id"] for record in lived):
        forms = [form for form in forms if form[2] != "again"]

    told = random.choice(histories)
    facts = []
    for form in random.sample(forms, random.choice([0, 1, 1, 2, 3])):
        views = random.choice([["here"], ["there"], BRANCHES])
        value = holds(form, views[0], told) if random.random() < 0.9 else random.random() < 0.5
        facts.append((form, views, value))
    left = [
        history
        for history in histories
        if all(holds(form, view, history) == value for form, views, value in facts for view in views)
    ]
    shown = f"{feasts} {[record['id'] for record in lived]} in {stages} {facts}"

    records = [HOURS, person("ann"), person("bob"), place("hall"), place("room", "hall"), place("yard")]
    records += [{"type": "branch", "id": branch} for branch in BRANCHES] + lived
    for id, (there, views) in feasts.items():
        records.append(event(id, DAY, others=True, **({"place": there} if there else {}), **where(views)))
    for index, (first, second) in enumerate(itertools.product(feasts, repeat=2)):
        records.append(statement(f"st_instant_{index}", {"precedes": {"a": first, "b": second}}))
    turned = []
    for index, (form, views, value) in enumerate(facts):
        held = proposition(form) if value else {"not": proposition(form)}
        if random.random() < 0.6:
            records.append(statement(f"st_{index}", held, **where(views)))
            if form[0] == "did" and form[2] != "again" and len(views) == 1 and feasts[form[1]][1] == BRANCHES:
                turned.append(statement(f"st_{index}", held, branches=[view for view in BRANCHES if view not in views]))
        else:
            learned = {"kind": "learns", "entity": "ann", "that": held}
            records.append(event(f"ev_learned_{index}", DAY + 8, effects=[learned], **where(views)))

    with akasha(records) as world:
        if bool(world.refused) == bool(left):
            yield f"{'refused' if world.refused else 'accepted'} with {len(left)} histories in {shown}"
        if world.refused or not left:
            return
        for view in BRANCHES:
            for form, answer in zip(forms, world.truths([proposition(form) for form in forms], view)):
                wanted = truth({holds(form, view, history) for history in left})
                if answer != wanted:
                    yield f"{form} in {view} is {answer}, not {wanted}, in {shown}"
        before = [grounds(world, forms, view) for view in BRANCHES]
        if turned and world.apply(turned)[0]:
            yield f"refused with {turned} said in the other branch, in {shown}"
        elif turned and before != [grounds(world, forms, view) for view in BRANCHES]:
            yield f"decided otherwise with {turned} said in the other branch, in {shown}"


def grounds(world, forms, view):
    """What decides each that is open in the branch."""
    items = [{"label": str(index), "proposition": proposition(form)} for index, form in enumerate(forms)]
    answers = world.ask("truth", {"branch": view, "grounds": True, "items": items})["items"]
    return [answer for answer in answers if answer["truth"] == "open"]


def life(random):
    """The records of what Bob lives through, and by branch the stage he is in at the feast, `None` for none."""
    kind = random.choice(["whole", "whole", "born", "dies", "again"])
    views = random.choice([BRANCHES, ["here"], ["there"]])
    day = random.choice([4, 16])
    is_before = day < DAY
    if kind == "born":
        # One born in one branch alone is in no other.
        stages = {branch: "born" if is_before and branch in views else None for branch in BRANCHES}
        return [event("ev_born", day, effects=[begins("bob")], **where(views))], stages
    if kind == "dies":
        stages = {branch: None if is_before and branch in views else "first" for branch in BRANCHES}
        return [event("ev_dies", day, effects=[ends("bob")], **where(views))], stages
    if kind == "again":
        stages = {branch: "again" if is_before and branch in views else "first" for branch in BRANCHES}
        dies = event("ev_dies", day, effects=[ends("bob")], **where(views))
        return [dies, event("ev_again", day + 1, effects=[begins("bob", "ev_dies")], **where(views))], stages
    return [], {branch: "first" for branch in BRANCHES}


def whereabouts(is_alive):
    """Where he may be at the instant, with every place he is in at some instant of its hour."""
    if not is_alive:
        yield None, frozenset()
        return
    for at in AROUND:
        for seen in itertools.product([set(), {"hall"}, {"hall", "room"}], [set(), {"yard"}]):
            if AROUND[at] <= set.union(*seen):
                yield at, frozenset(set.union(*seen))


def may_come(feast, stages, stays):
    """Whether he may have taken part: a stage of his is at the place in each branch the feast holds in."""
    there, views = feast
    held = [(stages[branch], at) for branch, (at, _) in zip(BRANCHES, stays) if branch in views]
    return all(stage is not None and (there is None or there in AROUND[at]) for stage, at in held)


def proposition(form):
    kind, name, what = form
    if kind == "at":
        return located("bob", name, "ev_feast")
    if kind == "hour":
        return {"located": {"entity": "bob", "place": name, "at": HOUR}}
    more = {"host": {"role": "host"}, "again": {"stage": "ev_again"}}.get(what, {})
    return {"did": {"entity": "bob", "event": name, **more}}


def where(views):
    return {} if views == BRANCHES else {"branches": views}
