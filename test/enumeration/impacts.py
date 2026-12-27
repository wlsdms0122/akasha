"""What a batch says that it changed, against the same questions asked before it and after it.

The world has two calendars and an era that start at events, so one new date may move many others. Ages and the
truths of what people say are asked in full on both sides of each batch."""

from akasha import person

EVENTS = ["ev_landing", "ev_reign", "ev_a", "ev_b", "ev_c", "ev_d"]
PEOPLE = ["ann", "bob", "cat", "dan"]


def check(akasha, random):
    records = {record["id"]: record for record in [*calendars(random), *(person(name) for name in PEOPLE)]}
    born = {"kind": "exists", "entity": random.choice(PEOPLE)}
    records["ev_born"] = {"type": "event", "id": "ev_born", "summary": "born", "time": {"at": {"day": 1}}}
    records["ev_born"]["effects"] = [born]
    for id in EVENTS:
        records[id] = happens(random, id)

    with akasha(list(records.values())) as world:
        if world.refused:
            return
        claims, ages = answers(world)
        for _ in range(3):
            put = happens(random, random.choice(EVENTS))
            refused, impact = world.apply([put])
            if refused:
                continue
            records[put["id"]] = put
            old_claims, old_ages = claims, ages
            claims, ages = answers(world)

            wanted = changes(old_claims, claims, {**old_claims, **claims})
            given = {entry["claim"]: (entry["old"], entry["new"]) for entry in impact["truth"] if "claim" in entry}
            if given != wanted:
                yield f"truths {given}, not {wanted}, by {put} in {list(records.values())}"
            # An impact gives the ages of those who take part in an event.
            present = {(id, entry["entity"]) for id in EVENTS for entry in records[id].get("participants", [])}
            wanted = changes(old_ages, ages, present)
            given = {(entry["event"], entry["entity"]): (entry["old"], entry["new"]) for entry in impact["age"]}
            if given != wanted:
                yield f"ages {given}, not {wanted}, by {put} in {list(records.values())}"


def changes(old, new, keys):
    return {key: (old.get(key), new.get(key)) for key in keys if old.get(key) != new.get(key)}


def answers(world):
    """The truth of each claim, and the ages of each person at each event."""
    claims = {claim["claim"]: claim["truth"] for claim in world.ask("claims", {}).get("claims", [])}
    ages = {(id, name): world.ask("age", {"entity": name, "at": id}).get("ages") for id in EVENTS for name in PEOPLE}
    return claims, ages


def calendars(random):
    reign = random.choice([{"after": "ev_reign"}, {"at": {"calendar": "colony", "sol": 3}}])
    tide = random.choice([{"day": 4}, {"calendar": "colony", "sol": 2}])
    return [
        {"type": "calendar", "id": "cal", "units": [{"name": "day"}], "eras": [{"name": "reign", "start": reign}]},
        calendar("colony", "sol", random.choice([1, 2]), "ev_landing"),
        calendar("tides", "ebb", 3, tide),
    ]


def calendar(id, unit, days, start):
    base = {"calendar": "cal", "unit": "day", "count": days}
    return {"type": "calendar", "id": id, "units": [{"name": unit}], "base": base, "start": start}


def date(random):
    count = random.randint(1, 12)
    return random.choice(
        [
            {"day": random.randint(1, 30)},
            {"calendar": "colony", "sol": count},
            {"era": "reign", "day": count},
            {"calendar": "tides", "ebb": count},
        ]
    )


def happens(random, id):
    """An event of a free form: when it is, who is there, what they say of it and what it changes."""
    record = {"type": "event", "id": id, "summary": id}
    others = [other for other in EVENTS if other != id]
    time = [
        {"at": date(random)} if random.random() < 0.9 else {random.choice(["after", "before"]): random.choice(others)}
        for _ in range(random.choice([0, 1, 1, 2]))
    ]
    present = random.sample(PEOPLE, random.choice([0, 1, 1, 1]))
    effects = []
    for name in present:
        mood = {"kind": "attribute", "entity": name, "key": "mood"}
        if random.random() < 0.7:
            said = [
                {"when": {"point": id, "time": [{"at": date(random)}]}},
                {"elapsed": {"from": id, "to": {"event": id, "point": "end"}, "value": {"day": 1}}},
                {"fluent": {**mood, "value": 1}, "at": id},
            ]
            effects.append({"kind": "says", "entity": name, "that": random.choice(said)})
        if random.random() < 0.4:
            effects.append({**mood, "value": random.randint(0, 1)})
    members = {"time": time, "participants": [{"entity": name} for name in present], "effects": effects}
    return {**record, **{name: value for name, value in members.items() if value}}
