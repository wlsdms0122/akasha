"""Places within one another, any of them built late, torn down or built again, and what contains what.

A place lies in its parent while both exist. Where its parent does not exist it may lie at any place that does, or
at none a record names, but never in what lies in it. So the histories of one instant are the ways to place these."""

import itertools

from akasha import HOURS, event, lives, located, person, place, statement, truth

NOW = 12


def check(akasha, random):
    parents = nesting(random)
    names = list(parents)
    lifes = {name: random.choice(LIVES) for name in names if random.random() < 0.5}
    standing = [name for name in names if stands(lifes.get(name, [(None, None)]))]
    if sum(is_left(name, parents, standing) for name in standing) > 4:
        return

    histories = list(placements(parents, standing))
    # Ann stays at one place, so she is in what contains it. In a place inside it she may be as well.
    home = random.choice([None] + standing)
    asked = [(a, b) for a in names for b in names if a != b]
    asked += [("ann", b) for b in names if home and not any(b != home and home in up.get(b, ()) for up in histories)]

    records = [HOURS, person("ann")] + [place(name, parent) for name, parent in parents.items()]
    for name, spans in lifes.items():
        records += lives(name, spans, 6)
    stay = {"participants": [{"entity": "ann", "place": home}]} if home else {}
    records.append(event("ev_now", NOW, **stay))

    def lies(entity, container, up):
        return container in up.get(home if entity == "ann" else entity, ())

    # What records say of where places lie: true together in one history more often than not.
    told = random.choice(histories)
    facts = []
    for pair in random.sample(asked, min(len(asked), random.choice([0, 1, 1, 2, 3, 4]))):
        facts.append((pair, lies(*pair, told) if random.random() < 0.8 else random.random() < 0.6))
    left = [up for up in histories if all(lies(*pair, up) == value for pair, value in facts)]
    shown = f"{parents} {lifes} ann {home} {facts}"

    with akasha(records) as world:
        if world.refused:
            yield f"refused: {world.refused} in {shown}"
            return
        said = [located(*pair, "ev_now") if value else {"not": located(*pair, "ev_now")} for pair, value in facts]
        refused = None
        if said:
            refused, _ = world.apply([statement(f"st_{index}", holds) for index, holds in enumerate(said)])
        if bool(refused) == bool(left):
            yield f"{'refused' if refused else 'accepted'} with {len(left)} histories in {shown}"
        if refused or not left:
            return
        asked = random.sample(asked, min(14, len(asked)))
        for pair, answer in zip(asked, world.truths([located(*pair, "ev_now") for pair in asked])):
            wanted = truth({lies(*pair, up) for up in left})
            if answer != wanted:
                yield f"{pair[0]} in {pair[1]} is {answer}, not {wanted}, in {shown}"


# The days on which the stages of a place begin and end, `None` for a side left open.
LIVES = [
    [(None, 9)],
    [(None, 9)],
    [(5, None)],
    [(None, 15)],
    [(None, 5), (8, None)],
    [(None, 5), (8, 10)],
]


def nesting(random):
    """Four to eight places by name, each with the one it is `within`: of any shape, or one place with branches."""
    names = [f"p{index}" for index in range(random.randint(4, 8))]
    root = random.choice([None, names[0]])
    parents = {names[0]: None}
    for index, name in enumerate(names[1:], 1):
        parents[name] = random.choice([root, names[index - 1], random.choice(names[:index])])
    return parents


def stands(spans):
    return any((first is None or first <= NOW) and (last is None or NOW < last) for first, last in spans)


def is_left(name, parents, standing):
    """Whether the place stands and the one it is `within` does not."""
    return name in standing and parents[name] is not None and parents[name] not in standing


def placements(parents, standing):
    """For each history, by place that stands, the places that contain it, itself among them."""
    left = [name for name in standing if is_left(name, parents, standing)]
    for picked in itertools.product([None] + standing, repeat=len(left)):
        links = {name: parents[name] for name in standing} | dict(zip(left, picked))
        up = {name: chain(name, links) for name in standing}
        if None not in up.values():
            yield up


def chain(name, links):
    """The places the links lead to from the place, itself first; `None` where they come back to one."""
    found = [name]
    while links[found[-1]] is not None:
        if links[found[-1]] in found:
            return None
        found.append(links[found[-1]])
    return found
