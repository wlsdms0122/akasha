"""What one who crosses from one branch to another knows, or believes, on either side.

Ann lives in the branch `here`, leaves it on a day and arrives in `there`. On some days she learns of a thing,
forgets it, acts on it, or a statement says that she knows it or does not. Besides, a history may have her come to
know it at one instant of each life by no recorded way, where nothing recorded began or ended her knowing before."""

import itertools

from akasha import HOURS, begins, ends, event, person, statement, truth

LEAVES = 10
# A day of the second life, in her own order, comes after every day of the first.
CROSSED = 100


def check(akasha, random):
    is_belief = random.random() < 0.3
    # Whether the event known of holds in both branches, or in the first alone.
    is_shared = is_belief or random.random() < 0.5
    happened = random.randint(1, 9)
    arrives = random.randint(1, 14)
    lives = {
        "here": days(random, range(1, LEAVES), happened, is_belief),
        "there": days(random, range(arrives + 1, arrives + 8), happened, is_belief),
    }
    asked = [("here", random.randint(2, 10))] + [("there", arrives + random.randint(1, 9)) for _ in range(2)]
    shown = f"{'belief' if is_belief else 'knowing'} shared {is_shared} of day {happened} arrives {arrives} {lives}"

    known = {"that": {"text": "t", "truth": True}} if is_belief else {"of": "ev_thing"}

    def holds(branch, id):
        stage = {"stage": "ev_arrives"} if branch == "there" else {}
        at = {"at": {"event": id, "point": "start"}}
        if is_belief:
            return {"believes": {"entity": "ann", **known, **at, **stage}}
        return {"knows": {"entity": "ann", "event": "ev_thing", **at, **stage}}

    records = [HOURS, person("ann"), {"type": "branch", "id": "here"}, {"type": "branch", "id": "there"}]
    records.append(event("ev_thing", happened, **({} if is_shared else {"branches": ["here"]})))
    records.append(event("ev_leaves", LEAVES, branches=["here"], effects=[ends("ann")]))
    records.append(event("ev_arrives", arrives, branches=["there"], effects=[begins("ann", "ev_leaves")]))
    for branch, life in lives.items():
        for day, what in life:
            id = f"ev_{branch}_{day}"
            effect = {"kind": "believes" if is_belief else "learns", "entity": "ann", **known}
            effect |= {"stage": "ev_arrives"} if branch == "there" else {}
            made = {
                "learns": {"effects": [effect]},
                "forgets": {"effects": [effect | {"ends": True}]},
                "acts": {"uses": [{key: value for key, value in effect.items() if key != "kind"}]},
            }.get(what, {})
            records.append(event(id, day, branches=[branch], **made))
            if what in ("knows", "lacks"):
                held = holds(branch, id)
                held = held if what == "knows" else {"not": held}
                records.append(statement(f"st_{branch}_{day}", held, branches=[branch]))
    records += [event(f"ev_asked_{index}", day, 3, branches=[branch]) for index, (branch, day) in enumerate(asked)]

    histories = list(comings(lives, happened, arrives, is_belief, is_shared))
    with akasha(records) as world:
        if bool(world.refused) == bool(histories):
            yield f"{'refused' if world.refused else 'accepted'} with {len(histories)} histories in {shown}"
        if world.refused or not histories:
            return
        first = lives["here"]
        whole = first + [(CROSSED + day, what) for day, what in lives["there"]]
        for index, (branch, day) in enumerate(asked):
            line, now = (first, day - 0.4) if branch == "here" else (whole, CROSSED + day - 0.4)
            wanted = truth({knows(line, came if branch == "there" else came[:1], now) for came in histories})
            answer = world.truths([holds(branch, f"ev_asked_{index}")], branch)[0]
            if answer != wanted:
                yield f"in {branch} on day {day} is {answer}, not {wanted}, in {shown}"


def days(random, life, happened, is_belief):
    """What happens to Ann on days of one life, in their order: nothing on the day of the event, and no learning of it
    before it. What is believed is no event to act on."""
    kinds = ["learns", "forgets", "acts", "acts", "knows", "knows", "lacks"]
    found = []
    for day in sorted(random.sample(list(life), random.choice([0, 1, 1, 2, 2, 3]))):
        what = random.choice(kinds)
        if is_belief:
            found.append((day, "knows" if what == "acts" else what))
        elif day != happened and (what != "learns" or day > happened):
            found.append((day, what))
    return found


def knows(line, came, now):
    """Whether she knows it at an instant of her own order: by the last recorded change, else from when she came to."""
    changes = [what for day, what in line if day <= now and what in ("learns", "forgets")]
    return changes[-1] == "learns" if changes else any(instant is not None and instant <= now for instant in came)


def comings(lives, happened, arrives, is_belief, is_shared):
    """For each history the instants, one for each life, at which she came to know it by no recorded way, or `None`."""
    first = lives["here"]
    second = [(CROSSED + day, what) for day, what in lives["there"]]
    earliest = 0 if is_belief else happened
    here = instants(first, earliest, LEAVES)
    there = [None]
    if is_shared:
        start = arrives if is_belief else max(arrives, happened)
        there = instants(first + second, CROSSED + start, CROSSED + arrives + 9)
    for came in itertools.product(here, there):
        if fits(first, came[:1], first) and fits(first + second, came, second):
            yield came


def instants(line, start, stop):
    """An instant between each two days of a stretch, and none; it lies before every recorded change."""
    first = min((day for day, what in line if what in ("learns", "forgets")), default=float("inf"))
    between = [start + quarter / 4 for quarter in range(1, 4 * (stop - start), 2)]
    return [None] + [instant for instant in between if instant < first]


def fits(line, came, life):
    """Whether what is recorded of the days of one life is so in the history."""
    for day, what in life:
        if what in ("knows", "lacks") and knows(line, came, day) != (what == "knows"):
            return False
        # One who acts on it came to know it before, though the knowing may have ended.
        had = [other for other, change in line if change in ("learns", "forgets") and other < day]
        if what == "acts" and not had and not any(instant is not None and instant <= day for instant in came):
            return False
    return True
