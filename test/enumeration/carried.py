"""Places carried off at one instant, each of which may lie in another, and the time a trip between them takes.

From the start of the event that moves them each is where its position puts it, but at an instant at which it takes part
in an event. So the histories are the ways to put each somewhere at each instant asked of. In one history the least
that the rules give is what contains what: whether one place contains another may rest on whether others do, at that
instant or at the one a trip leaves. Each way is counted, so an answer that is too strict differs, and one that leaves
too much open."""

import itertools

from akasha import HOURS, event, person, place, statement, truth

# The hours the places are carried off at and asked of. Events lie within an hour, so two are at least 3 apart, and no
# route takes a time that lies within an hour of what is between two of them.
STARTS = (0, 4, 8, 12)
TRAVELS = (0, 2, 6, 6, 10, 10, 14, 30)


def check(akasha, random):
    movers = [f"m{index}" for index in range(random.choice([2, 2, 3]))]
    still = ["h0", "h1", "yard"]
    names = movers + still
    asked = range(1, 1 + (1 if len(movers) == 3 else 2))
    within = {name: None for name in names}
    if random.random() < 0.3:
        within["h1"] = "h0"
    for index, name in enumerate(movers):
        within[name] = random.choice([None, "h0", "h1", *movers[:index], *movers[:index]])
    # The place each mover is at in an event, by mover and instant, and that Ann is.
    met = {}
    for name in movers + ["ann"]:
        for at in asked:
            if random.random() < 0.35:
                met[name, at] = random.choice([other for other in names if other != name])
    routes = [(*random.sample(names, 2), random.choice(TRAVELS)) for _ in range(random.choice([1, 2, 2, 3]))]

    histories = list(put(names, movers, within, met, routes, asked))
    if not histories:
        return
    pairs = [(a, b, at) for at in asked for a in movers + ["ann"] for b in names if a != b]
    told = random.choice(histories)
    facts = [
        (pair, (pair in told) if random.random() < 0.85 else random.random() < 0.5)
        for pair in random.sample(pairs, random.choice([0, 1, 1, 2, 2, 3]))
    ]
    left = [history for history in histories if all((pair in history) == value for pair, value in facts)]
    shown = f"{within} {met} {routes} {facts}"

    records = [HOURS, person("ann")] + [place(name, parent) for name, parent in within.items()]
    moves = [{"kind": "location", "entity": name, "place": "yard"} for name in movers]
    records.append({**event("ev_0", 1, STARTS[0], effects=moves), "end": {"at": {"day": 20, "hour": 0}}})
    del records[-1]["duration"]
    for at in asked:
        there = [{"entity": name, "place": met[name, at]} for name in movers + ["ann"] if (name, at) in met]
        records.append(event(f"ev_{at}", 1, STARTS[at], **({"participants": there} if there else {})))
        # It ends as it starts, so where each place is there is asked of at one instant.
        records.append(statement(f"st_at_{at}", {"precedes": {"a": f"ev_{at}", "b": f"ev_{at}"}}))
    for index, (a, b, hours) in enumerate(routes):
        records.append({"type": "route", "id": f"rt_{index}", "a": a, "b": b, "travel": {"hour": hours}})

    with akasha(records) as world:
        if world.refused:
            if world.refused["phase"] != "checks":
                yield f"refused by {world.refused} in {shown}"
            return
        said = [located(*pair) if value else {"not": located(*pair)} for pair, value in facts]
        if said:
            refused, _ = world.apply([statement(f"st_{index}", holds) for index, holds in enumerate(said)])
            # A pair of stays may fail `travel` in each history that is left, which is a refusal by the checks.
            if refused and refused["phase"] == "checks":
                return
            if bool(refused) == bool(left):
                yield f"{'refused' if refused else 'accepted'} with {len(left)} histories in {shown}"
            if refused or not left:
                return
        asked_of = random.sample(pairs, min(10, len(pairs)))
        for pair, answer in zip(asked_of, world.truths([located(*pair) for pair in asked_of])):
            wanted = truth({pair in history for history in left})
            if answer != wanted:
                yield f"{pair[0]} in {pair[1]} at {pair[2]} is {answer}, not {wanted}, in {shown}"


def located(entity, container, at):
    return {"located": {"entity": entity, "place": container, "at": {"event": f"ev_{at}", "point": "start"}}}


def put(names, movers, within, met, routes, asked):
    """What contains what in each history: the triples of what is contained, what contains it and when."""
    choices = [[None, *(other for other in names if other != name)] for _ in asked for name in movers]
    for chosen in itertools.product(*choices):
        position = dict(zip(((name, at) for at in asked for name in movers), chosen))
        # At the instant they are carried off each is still where it was.
        stays = {(name, 0): {within[name]} - {None} for name in movers}
        links = dict(stays)
        for at in asked:
            for name in movers:
                stays[name, at] = {met[name, at]} if (name, at) in met else set()
                links[name, at] = stays[name, at] | ({position[name, at]} - {None})
        for name in names:
            if name not in movers:
                for at in (0, *asked):
                    stays[name, at] = links[name, at] = {within[name]} - {None}
        if any(name in above(links, name, at, False) for name in movers for at in (0, *asked)):
            continue
        contained = least(names, movers, stays, links, position, routes, asked)
        for ann in itertools.product([None, *names], repeat=len(asked)):
            history = set(contained)
            for at, home in zip(asked, ann):
                there = {("ann", other, at) for other in names}
                here = {("ann", when): {met["ann", when]} if ("ann", when) in met else set() for when in asked}
                found = lying("ann", at, home, names, here, stays, links, routes, asked, contained)
                history |= there & {("ann", other, at) for other in found}
            yield history


def least(names, movers, stays, links, position, routes, asked):
    """The least set of containments that the rules give, from nothing up."""
    contained = set()
    while True:
        found = set()
        for name in names:
            for at in (0, *asked):
                home = position.get((name, at)) if name in movers else None
                found |= {
                    (name, other, at)
                    for other in lying(name, at, home, names, stays, stays, links, routes, asked, contained)
                }
        if found == contained:
            return contained
        contained = found


def lying(name, at, home, names, own, stays, links, routes, asked, contained):
    """The places that contain the one named at the instant, by what `contained` gives of the others."""

    def contains(container, other, when):
        return container == other or (other, container, when) in contained

    def is_ruled_out(container):
        for when in (0, *asked):
            for there in own.get((name, when), ()):
                if contains(container, there, at) and when == at:
                    return False
                if when == at:
                    # In the stay itself any travel time is too long, and so is none.
                    if travel(name, there, at, container, at, names, stays, links, routes, contains) != 0:
                        return True
                    continue
                if contains(container, there, at):
                    continue
                trip = (there, when, container, at) if when < at else (container, at, there, when)
                needed = travel(name, *trip, names, stays, links, routes, contains)
                if needed is not None and abs(STARTS[at] - STARTS[when]) < needed:
                    return True
        return False

    found = {
        other for there in own.get((name, at), ()) for other in names if other != name and contains(other, there, at)
    }
    if home:
        found |= {
            other for other in names if other != name and contains(other, home, at) and not is_ruled_out(other)
        }
    return found


def travel(goer, start, left, end, arrived, names, stays, links, routes, contains):
    """The travel time of a trip, `None` where there is none."""
    if any(contains(a, b, when) for a, b in ((start, end), (end, start)) for when in (left, arrived)):
        return 0

    def is_near(place, other, when):
        """Whether a place of a route contains the end of the trip, or the records have it lie in it."""
        return contains(place, other, when) or (place != goer and other in above(stays, place, when, True, goer))

    leading, serving = [], []
    for a, b, hours in routes:
        for one, other in ((a, b), (b, a)):
            if is_near(one, start, left) and is_near(other, end, arrived):
                leading.append(hours)
            if hours and start in under(links, one, left, names) and end in under(links, other, arrived, names):
                serving.append(hours)
    if 0 in leading:
        return 0
    return min([*leading, max(serving)]) if serving else None


def above(links, name, when, is_whole, without=None):
    """The places the links lead to from the one named, itself among them where `is_whole`, and past none `without`."""
    found = {name} if is_whole else set()
    left = [name]
    while left:
        lower = left.pop()
        if lower == without:
            continue
        for upper in links.get((lower, when), ()):
            if upper not in found:
                found.add(upper)
                left.append(upper)
    return found


def under(links, container, when, names):
    """The places that are put in the one named, itself among them."""
    return {name for name in names if container in above(links, name, when, True)}
