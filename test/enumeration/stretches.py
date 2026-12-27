"""Whether a traveller was in a harbour at some instant of a time of several stretches, such as the second day of a
week.

She is in a ship for a while, the ship in the harbour or in a dock for a while, and the dock in the harbour for a
while. Outside these a history may have each of them nowhere. So she was there in every history exactly where,
however the ends lie within their days, some instant of the time lies in every one of the stays at once."""

import itertools

from akasha import person, place

WEEK = 4
WEEKS = 4
# The instants of a day looked at: an end of a stay lies on one of the first four, and the odd ones lie between ends.
STEPS = 8

CALENDAR = {
    "type": "calendar",
    "id": "cal",
    "units": [{"name": "week"}, {"name": "day", "per": WEEK}],
    "parts": [{"name": "middle", "of": "week", "from": 2, "to": 3}],
}


def check(akasha, random):
    aboard = days(random)
    moored = days(random, is_apart=True)
    docked = days(random, is_apart=True) if random.random() < 0.4 else None
    form, holds = time(random)

    records = [CALENDAR, person("mara")] + [place(name) for name in ("ship", "harbour", "sea", "dock", "yard")]
    sailing = {"place": "ship", "participants": [{"entity": "mara"}], "end": date(aboard[1])}
    records.append(happens("ev_sail", aboard[0], **sailing))
    records.append(puts("ev_moor", moored[0], "ship", "dock" if docked else "harbour"))
    records.append(puts("ev_leave", moored[1], "ship", "sea"))
    if docked:
        records.append(puts("ev_dock", docked[0], "dock", "harbour"))
        records.append(puts("ev_undock", docked[1], "dock", "yard"))
    shown = f"aboard {aboard} moored {moored} docked {docked} at {form}"

    with akasha(records) as world:
        if world.refused:
            yield f"refused by {world.refused}, in {shown}"
            return
        answer = world.truths([{"located": {"entity": "mara", "place": "harbour", "at": form}}])[0]
        is_always = all(
            any(holds(now, stays[1][0]) for now in shared(stays))
            for stays in itertools.product(*(spans(stay) for stay in (aboard, moored, docked) if stay))
        )
        if answer == "undecided" or (answer == "true") != is_always:
            yield f"{answer}, though {'' if is_always else 'not '}so in every history, in {shown}"


def days(random, is_apart=False):
    """Two days in order, not the same one where they are `is_apart`."""
    first, last = sorted(random.choices(range(WEEKS * WEEK), k=2))
    return days(random, is_apart) if is_apart and first == last else (first, last)


def time(random):
    """A form of a time, and whether an instant is of it, given the instant the ship was moored."""
    day = random.randint(1, WEEK)
    week = random.randint(1, WEEKS)
    after = {"after": {"event": "ev_moor", "point": "start"}}
    return random.choice(
        [
            ({"at": {"day": day}}, lambda now, moor: now // STEPS % WEEK == day - 1),
            ({"part": "middle"}, lambda now, moor: now // STEPS % WEEK in (1, 2)),
            ({"at": {"week": week}}, lambda now, moor: now // STEPS // WEEK == week - 1),
            ([{"at": {"day": day}}, after], lambda now, moor: now // STEPS % WEEK == day - 1 and now > moor),
        ]
    )


def spans(stay):
    """Where the two ends of a stay may lie within their days."""
    first, last = (range(day * STEPS, (day + 1) * STEPS, 2) for day in stay)
    return [(start, stop) for start, stop in itertools.product(first, last) if start <= stop]


def shared(stays):
    """The instants that lie in every one of the stays."""
    return range(max(start for start, _ in stays), min(stop for _, stop in stays) + 1)


def date(day):
    return {"at": {"week": day // WEEK + 1, "day": day % WEEK + 1}}


def happens(id, day, **more):
    return {"type": "event", "id": id, "summary": id, "time": date(day), **more}


def puts(id, day, entity, there):
    """An event that moves the entity by a way no route of the world gives, so that no trip rules it out."""
    return happens(id, day, effects=[{"kind": "location", "entity": entity, "place": there, "way": "towed"}])
