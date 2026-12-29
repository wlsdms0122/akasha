"""A ship that sinks and is raised, once or twice, moved by events that name no stage, and where it is on each day.

Each time the ship is there it begins in the place it is `within`, and lies where its last move put it until it sinks.
A move is of the time the ship is there for, so a move before the ship sank says nothing of the ship once raised."""

from akasha import HOURS, event, lives, located, place, statement


def check(akasha, random):
    names = ["p0", "p1", "p2"]
    home = random.choice([None, "p0"])
    edges = sorted(random.sample(range(4, 40), random.choice([1, 2, 3, 4])))
    if random.random() < 0.5:
        edges = [None] + edges
    if len(edges) % 2:
        edges.append(None)
    spans = list(zip(edges[::2], edges[1::2]))

    def span(day):
        return next((s for s in spans if (s[0] is None or s[0] < day) and (s[1] is None or day < s[1])), None)

    days = [day for day in range(1, 44) if day not in edges]
    random.shuffle(days)
    moved = [day for day in days if span(day)][: random.choice([1, 1, 2, 3])]
    moves = sorted((day, random.choice(names)) for day in moved)
    asked = sorted(day for day in days if day not in moved)[:: random.choice([3, 4])]

    records = [HOURS, place("ship", home)] + [place(name) for name in names] + lives("ship", spans, 6)
    for index, (day, name) in enumerate(moves):
        effect = {"kind": "location", "entity": "ship", "place": name}
        records.append(event(f"ev_move_{index}", day, effects=[effect]))
    records += [event(f"ev_day_{day}", day) for day in asked]
    shown = f"{spans} from {home} moves {moves}"

    def lies(name, day):
        there = span(day)
        put = [to for moment, to in moves if moment < day and span(moment) == there]
        return there is not None and name == (put[-1] if put else home)

    with akasha(records) as world:
        if world.refused:
            yield f"refused: {world.refused} in {shown}"
            return
        pairs = [(day, name) for day in asked for name in names]
        for (day, name), answer in zip(pairs, world.truths([located("ship", b, f"ev_day_{a}") for a, b in pairs])):
            if answer != str(lies(name, day)).lower():
                yield f"in {name} on day {day} is {answer}, not {lies(name, day)}, in {shown}"
        # What is said is accepted exactly where it is so.
        day, name = random.choice(pairs)
        refused, _ = world.apply([statement("st_said", located("ship", name, f"ev_day_{day}"))])
        if bool(refused) == lies(name, day):
            yield f"in {name} on day {day} is {'refused' if refused else 'accepted'}, in {shown}"
