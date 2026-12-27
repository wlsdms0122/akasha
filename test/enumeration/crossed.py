"""Worlds that cross two or three features of the records at random, held to the laws of `laws.py`.

A feature is a function that adds records to a scene, over the places and the people the ones before it made, and
says what may be asked of them. A new feature of the records takes one more here, and is then crossed with all."""

import itertools

from akasha import HOURS, begins, ends, event, lives, person, place, route
from laws import walk
from places import LIVES, NOW, nesting

BRANCHES = ["left", "right"]


def check(akasha, random):
    scene = Scene(random)
    crossed = sorted(random.sample(range(len(FEATURES)), random.choice([2, 2, 3])))
    for index in crossed:
        FEATURES[index](scene)
    asked = [scene.asked(scene.moment()) for _ in range(9)]
    names = " and ".join(FEATURES[index].__name__ for index in crossed)
    for line in walk(akasha, random, scene.records, asked, scene.moments, scene.branches):
        yield f"{names}: {line}"


class Scene:
    """The records of a world being made, and what may be asked of it."""

    def __init__(self, random):
        self.random = random
        self.places = ["sea", "marsh", "dock"]
        # The places that no other is `within`, or that events move or leave without their parent.
        self.wanderers = []
        self.people = ["ann"]
        # The day and the hour of each event asked at, `None` where no date gives them.
        self.moments = {"ev_now": (NOW, 12)}
        self.records = [HOURS, person("ann"), *(place(name) for name in self.places), event("ev_now", NOW)]
        # What a feature adds to ask, each a function of a point or a time.
        self.forms = []
        self.branches = []

    def happens(self, id, day, hour=12, hours=0, **more):
        self.records.append(event(id, day, hour, hours, **more))
        self.moments[id] = (day, hour)

    def moment(self):
        """A point to ask at: now more often than not."""
        return "ev_now" if self.random.random() < 0.6 else self.random.choice(list(self.moments))

    def asked(self, at):
        """A proposition read at the anchor or the time."""
        if self.forms and self.random.random() < 0.5:
            return self.random.choice(self.forms)(at)
        entity = self.random.choice(self.people + self.wanderers)
        name = self.random.choice([name for name in self.places if name != entity])
        return {"located": {"entity": entity, "place": name, "at": at}}


# Features


def nests(scene):
    """Places within one another, built late, torn down or built again."""
    random = scene.random
    parents = nesting(random)
    names = list(parents)[:5]
    for name in names:
        scene.records.append(place(name, parents[name]))
        if random.random() < 0.6:
            spans = random.choice(LIVES)
            scene.records += lives(name, spans, 6)
            scene.forms.append(lambda at, name=name: {"exists": {"entity": name, "at": at}})
    scene.places += names
    scene.wanderers += [name for name in names if parents[name]]


def movers(scene):
    """Places that events move, over a while or at once."""
    random = scene.random
    names = ["raft", "skiff", "cart"][: random.choice([1, 2, 2, 3])]
    scene.records += [place(name, random.choice([None, None, "dock"])) for name in names]
    scene.places += names
    scene.wanderers += names
    for name in names:
        for index in range(random.choice([0, 1, 1, 2])):
            there = random.choice([other for other in scene.places if other != name])
            effects = [{"kind": "location", "entity": name, "place": there}]
            day = random.choice([4, 8, 10, 14]) + index
            scene.happens(f"ev_{name}_{index}", day, 9, random.choice([0, 0, 24]), effects=effects)


def roads(scene):
    """Least times between places, and a stay that they reach from."""
    random = scene.random
    for index in range(random.choice([1, 2, 3])):
        scene.records.append(route(f"road_{index}", *random.sample(scene.places, 2), random.choice([0, 1, 2, 3, 5, 8])))
    stays(scene, "trip")


def stays(scene, id):
    """An event or two that find someone, or a place that moves, at a place."""
    random = scene.random
    for index in range(random.choice([1, 1, 2])):
        entity = random.choice(scene.people + scene.wanderers)
        there = random.choice([name for name in scene.places if name != entity])
        present = {"participants": [{"entity": entity}], "place": there}
        scene.happens(f"ev_{id}_{index}", random.choice([7, 9, 11, 13, 16]) + index, 15, **present)


def doors(scene):
    """One at two or three places at once, joined by ways that take no time."""
    random = scene.random
    rooms = random.sample(scene.places, random.choice([2, 3]))
    for index, (a, b) in enumerate(itertools.combinations(rooms, 2)):
        scene.records.append(route(f"door_{index}", a, b, 0))
    others = [name for name in scene.wanderers if name not in rooms]
    entity = random.choice(scene.people + others)
    for name in rooms:
        scene.happens(f"ev_in_{name}", NOW - 1, 0, 48, place=name, participants=[{"entity": entity}])


def means(scene):
    """Ways of travel: a route that only a cart takes, and those who came by it, or in a way of their own."""
    random = scene.random
    a, b, c = random.sample(scene.places, 3)
    scene.records += [
        route("rt_walk", a, b, random.choice([1, 2])),
        {**route("rt_cart", a, b, random.choice([3, 5])), "means": "cart"},
        {**route("rt_far", b, c, random.choice([1, 4])), **random.choice([{}, {"means": "cart"}])},
    ]
    entity = random.choice(scene.people)
    for index, (there, day) in enumerate(zip(random.sample([a, b, c], 2), sorted(random.sample(range(5, 18), 2)))):
        came = random.choice([{}, {"means": "cart"}, {"means": "cart"}, {"way": "flown"}])
        effects = [{"kind": "location", "entity": entity, "place": there, **came}]
        scene.happens(f"ev_ride_{index}", day, 18, effects=effects)


def periods(scene):
    """A time of many stretches: the nights a route is open in, and what is so at some noon after an event."""
    random = scene.random
    a, b = random.sample(scene.places, 2)
    first = random.choice(list(scene.moments))
    open_at = random.choice([{"at": {"hour": 2}}, {"after": first}, {"before": first}])
    scene.records.append({**route("rt_ford", a, b, random.choice([1, 3])), "period": open_at})
    stays(scene, "ford")
    entity = random.choice(scene.people + scene.wanderers)
    there = random.choice([name for name in scene.places if name != entity])
    window = [{"at": {"hour": random.choice([12, 15, 18])}}, {random.choice(["after", "before"]): first}]
    scene.forms.append(lambda _: {"located": {"entity": entity, "place": there, "at": window}})


def undated(scene):
    """Events that no date places, or that only another one does."""
    random = scene.random
    for index in range(random.choice([1, 2])):
        other = random.choice(list(scene.moments))
        placed = random.choice([None, {"after": other}, {"before": other}, {"at": {"day": NOW}}])
        time = {"time": placed} if placed else {}
        id = f"ev_some_{index}"
        entity = random.choice(scene.people + scene.wanderers)
        there = random.choice([name for name in scene.places if name != entity])
        present = {"participants": [{"entity": entity, "place": there}]} if random.random() < 0.5 else {}
        scene.records.append({"type": "event", "id": id, "summary": id, "duration": {"hour": 0}, **time, **present})
        scene.moments[id] = None
        scene.forms.append(lambda _, id=id, other=other: {"precedes": {"a": id, "b": other}})
        day = {"at": {"day": random.choice([5, NOW, 15])}}
        scene.forms.append(lambda _, id=id, day=day: {"when": {"point": id, "time": day}})


def bodies(scene):
    """One who is in the world in two stages at once after they divide."""
    random = scene.random
    scene.records.append(person("bob"))
    scene.people.append("bob")
    scene.happens("ev_divides", random.choice([3, 8]), 1, effects=[ends("bob")])
    starts = ["ev_first", "ev_second"]
    for start in starts:
        there = {"place": random.choice(scene.places)} if random.random() < 0.6 else {}
        present = {"participants": [{"entity": "bob"}]} if there else {}
        scene.happens(start, random.choice([9, 10, 12]), 2, effects=[begins("bob", "ev_divides")], **there, **present)
    if random.random() < 0.6:
        present = {"participants": [{"entity": "bob"}], "place": random.choice(scene.places)}
        scene.happens("ev_seen", random.choice([11, 13]), 15, **present)
    if random.random() < 0.3:
        stop = {**ends("bob"), **random.choice([{}, {"stage": "ev_first"}])}
        scene.happens("ev_dies", 14, 1, effects=[stop])
    there = random.choice(scene.places)
    scene.forms += [
        lambda at, start=start: {"located": {"entity": "bob", "stage": start, "place": there, "at": at}}
        for start in starts
    ]
    scene.forms.append(lambda at: {"exists": {"entity": "bob", "at": at}})


def crowds(scene):
    """An event with others than those it lists."""
    random = scene.random
    present = {"place": random.choice(scene.places)} if random.random() < 0.8 else {}
    scene.happens("ev_feast", random.choice([NOW, 13]), 12, random.choice([0, 24]), others=True, **present)
    for entity in scene.people + scene.wanderers[:1]:
        scene.forms.append(lambda _, entity=entity: {"did": {"entity": entity, "event": "ev_feast"}})


def knowing(scene):
    """Events that some learn of, forget or act on."""
    random = scene.random
    scene.happens("ev_fire", random.choice([2, 10]), **({"public": True} if random.random() < 0.2 else {}))
    known = random.choice([{"of": "ev_fire"}, {"that": {"text": "the song", "truth": True}}])
    asked = {"event": "ev_fire"} if "of" in known else known
    for index in range(random.choice([0, 1, 2])):
        change = {"entity": random.choice(scene.people), **known}
        made = random.choice(
            [
                {"effects": [{"kind": "learns", **change}]},
                {"effects": [{"kind": "learns", **change, "ends": True}]},
                {"uses": [change]},
            ]
        )
        scene.happens(f"ev_told_{index}", 11 + 3 * index, 4, **made)
    for entity in scene.people:
        scene.forms.append(lambda at, entity=entity: {"knows": {"entity": entity, **asked, "at": at}})
    scene.forms.append(lambda at: {"knows": {**asked, "at": at, "except": ["ann"]}})


def moods(scene):
    """A mood that lasts for a while, or until another."""
    random = scene.random
    entity = random.choice(scene.people)
    mood = {"kind": "attribute", "entity": entity, "key": "mood"}
    for index in range(random.choice([0, 1, 2])):
        lasts = {"lasts": random.choice([{"day": 2}, {"least": {"day": 1}, "most": {"day": 6}}])}
        effect = {**mood, "value": random.choice(["glad", "sad"]), **(lasts if random.random() < 0.7 else {})}
        scene.happens(f"ev_mood_{index}", random.choice([6, 9]) + index, 8, effects=[effect])
    for value in ("glad", "sad"):
        scene.forms.append(lambda at, value=value: {"fluent": {**mood, "value": value}, "at": at})


def fork(scene):
    """Two branches, with some of the events, the routes and the statements in one of them alone."""
    scene.branches = BRANCHES
    for record in scene.records:
        # A place that begins in one branch alone has no first stage in the other.
        is_start = any(effect["kind"] == "exists" for effect in record.get("effects", []))
        if record["type"] in ("event", "route") and record["id"] != "ev_now" and not is_start:
            if scene.random.random() < 0.6:
                record["branches"] = [scene.random.choice(BRANCHES)]
    scene.records += [{"type": "branch", "id": branch} for branch in BRANCHES]


# In the order they are made in, as a later one may name what an earlier one made.
FEATURES = [nests, movers, bodies, undated, roads, doors, means, periods, crowds, knowing, moods, fork]
