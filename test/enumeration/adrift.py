"""Cities that fell, with the towers they left and the things that ride about, held to the laws of `laws.py`.

A tower whose city is gone may lie at any place that stands. Roads from where the city was, and who was seen in what,
bound where that is, so whether one thing is in another often hangs on where a third is. A thing may also lie at
several shores at once, where doors that take no time join them."""

import itertools

from akasha import HOURS, begins, ends, event, located, person, place, route
from laws import walk

NOW = 7


def check(akasha, random):
    parents = {"sea": None, "marsh": None, "dock": None}
    cities = [f"city{index}" for index in range(random.choice([1, 1, 2, 2, 3]))]
    for index, city in enumerate(cities):
        parents[city] = random.choice([None, None, None, "marsh", cities[0] if index else None])
    towers = [f"tower{index}" for index in range(random.choice([1, 2, 2, 3]))]
    parents |= {tower: random.choice(cities) for tower in towers}
    if random.random() < 0.3:
        parents["room"] = random.choice(towers)
        towers.append("room")
    movers = ["raft", "skiff", "cart"][: random.choice([0, 1, 1, 2, 2, 3])]
    people = ["bob", "ann"][: random.choice([1, 1, 2])]
    places = list(parents) + movers

    records = [HOURS] + [person(name) for name in people]
    records += [place(name, parent) for name, parent in parents.items()] + [place(name) for name in movers]
    for index in range(random.choice([0, 1, 1, 2, 2, 3])):
        a, b = random.sample(places, 2)
        a = random.choice(cities) if random.random() < 0.6 else a
        if a != b:
            records.append(route(f"road_{index}", a, b, random.choice([0, 1, 2, 3, 3, 5])))
    for city in cities:
        if random.random() < 0.85:
            records.append(event(f"ev_{city}_falls", random.choice([4, 5, 5]), effects=[ends(city)]))
            if random.random() < 0.15:
                rises = [begins(city, f"ev_{city}_falls")]
                records.append(event(f"ev_{city}_rises", random.choice([8, 10]), effects=rises))
    if random.random() < 0.6:
        records.append(event("ev_dock_sinks", 5, effects=[ends("dock")]))
    for name in movers:
        there = random.choice(["dock", "dock", random.choice([other for other in places if other != name]), None])
        if there:
            effects = [{"kind": "location", "entity": name, "place": there}]
            records.append(event(f"ev_{name}_moves", random.choice([1, 2, 3, 6]), effects=effects))
    if movers and random.random() < 0.4:
        shores = random.sample(["sea", "marsh", "isle"], random.choice([2, 3, 3]))
        records.append(place("isle"))
        places.append("isle")
        for index, (a, b) in enumerate(itertools.combinations(shores, 2)):
            records.append(route(f"door_{index}", a, b, 0))
        moored = {"participants": [{"entity": movers[0]}]}
        records += [event(f"ev_at_{shore}", NOW - 1, 0, 48, place=shore, **moored) for shore in shores]
        records.append(route("road_shore", random.choice(cities), random.choice(shores), 3))
    if random.random() < 0.3:
        seen = {"participants": [{"entity": random.choice(people + movers)}]}
        records.append(event("ev_seen", 6, place=random.choice(["sea", "marsh"]), **seen))
    records.append(event("ev_now", NOW))

    pairs = [(a, b) for a in people + movers + towers for b in places if a != b and parents.get(a) != b]
    asked = [located(*pair, "ev_now") for pair in random.sample(pairs, min(len(pairs), 12))]
    yield from walk(akasha, random, records, asked, {"ev_now": (NOW, 12)})
