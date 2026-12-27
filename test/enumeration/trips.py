"""One traveller with two stays, among places built late or torn down early, and the roads between them.

Every date is known, so there is one history: the refusal of the trip with the time it needs, the `route` question
with the shortest recorded time, and where the traveller is on other days all follow from the places as they are on
a day."""

import itertools

from akasha import HOURS, begins, ends, event, located, person, place, route

PLACES = ["field", "mill", "town", "hall", "gate"]
PARENTS = {"hall": "town", "gate": "town"}
LENGTHS = [1, 2, 3, 5, 8, 12]
LAST = 99


class Land:
    """The places on each day, and the roads between them."""

    def __init__(self, random):
        self.lives = {}
        for name in PARENTS:
            a, b, c, d = sorted(random.sample(range(1, 24), 4))
            self.lives[name] = random.choice(
                [
                    [(0, LAST)],
                    [(a, LAST)],
                    [(0, b)],
                    [(a, b)],
                    [(0, b), (c, LAST)],
                    [(a, b), (c, LAST)],
                    [(a, b), (c, d)],
                ]
            )
        # A place begins and ends in the morning of its day, and a stay at noon; the one edge that a stay's own event
        # makes lies at the stay.
        self.tied = None
        # Which of the two stays that is.
        self.stay = 0
        self.roads = []

    def edges(self):
        """The place, the stage, the side and the day of each beginning and end."""
        for name, spans in self.lives.items():
            for index, span in enumerate(spans):
                for side, day in enumerate(span):
                    if 0 < day < LAST:
                        yield name, index, side, day

    def instant(self, name, index, side):
        day = self.lives[name][index][side]
        return day if self.tied == (name, index, side, day) else day - 0.25

    def stands(self, name, first, last):
        """Whether one stage of the place holds both instants."""
        return name not in self.lives or any(
            self.instant(name, index, 0) <= first and last <= self.instant(name, index, 1)
            for index in range(len(self.lives[name]))
        )

    def contains(self, container, name, now):
        is_in = container == name or PARENTS.get(name) == container
        return is_in and self.stands(name, now, now) and self.stands(container, now, now)

    def touches(self, one, other, now):
        return self.contains(one, other, now) or self.contains(other, one, now)

    def directions(self):
        for a, b, days in self.roads:
            yield a, b, days
            yield b, a, days

    def needed(self, start, left, end, arrived):
        """The least days from `start`, left at one instant, to `end`, reached at another; `None` for no bound."""
        if self.touches(start, end, left) or self.touches(start, end, arrived):
            return 0
        leading = [
            days
            for a, b, days in self.directions()
            if self.touches(a, start, left) and self.touches(b, end, arrived)
        ]
        serves = any(
            self.contains(a, start, left) and self.contains(b, end, arrived) for a, b, _ in self.directions()
        )
        return min(leading) if serves else None

    def shortest(self, start, left, end, arrived):
        """The least days over the roads one after another between the two places, `None` where no chain joins them."""
        starts = {a for a in PLACES if self.contains(a, start, left) and not self.contains(a, end, arrived)}
        stops = {b for b in PLACES if self.contains(b, end, arrived) and not self.contains(b, start, left)}
        if self.chained(starts, stops) is None:
            return None
        starts |= {a for a in PLACES if self.contains(start, a, left)}
        stops |= {b for b in PLACES if self.contains(end, b, arrived)}
        return self.chained(starts, stops)

    def chained(self, starts, stops):
        least = dict.fromkeys(starts, 0)
        for _ in PLACES:
            for a, b, days in self.directions():
                if a in least and least[a] + days < least.get(b, float("inf")):
                    least[b] = least[a] + days
        return min((least[b] for b in stops if least.get(b)), default=None)

    def records(self, events):
        """The places, the roads and the events that begin and end places, with what the events given begin or end."""
        records = [place(name, PARENTS.get(name)) for name in PLACES]
        records += [route(f"road_{index}", *road) for index, road in enumerate(self.roads)]
        stop = None
        for name, index, side, day in self.edges():
            effect = ends(name) if side else begins(name, *([stop] if index else []))
            if self.tied == (name, index, side, day):
                made = events[self.stay]
                made["effects"] = [effect]
            else:
                made = event(f"ev_{name}_{'ends' if side else 'begins'}_{index}", day, 6, effects=[effect])
                records.append(made)
            stop = made["id"] if side else stop
        return records


def check(akasha, random):
    land = Land(random)
    stays = travel(land, random)
    (_, left, start), (arrived, _, end) = stays
    needed = land.needed(start, left, end, arrived)
    fails = needed is not None and arrived - left < needed
    events = [
        event(f"ev_stay_{index}", first, hours=24 * (last - first), participants=[{"entity": "ann", "place": name}])
        for index, (first, last, name) in enumerate(stays)
    ]
    days = random.sample(range(1, 25), 3)
    asked = [event(f"ev_day_{day}", day, 15) for day in days]
    shown = f"{land.lives} tied {land.tied} roads {land.roads} stays {stays}"

    with akasha([HOURS, person("ann")] + land.records(events) + events + asked) as world:
        if world.refused:
            reason = world.refused["reasons"][0]
            if not fails or world.refused["phase"] != "checks" or reason["needed"] != 24 * needed:
                yield f"refused by {world.refused}, needed {needed}, in {shown}"
            return
        if fails:
            yield f"accepted, needed {needed}, in {shown}"
            return

        known = land.shortest(start, left, end, arrived)
        is_apart = not any(land.touches(start, end, now) for now in (left, arrived))
        wanted = [24 * known] if known is not None and is_apart and arrived - left < known else []
        questions = [found["known"] for found in world.ask("open", {})["questions"] if found["kind"] == "route"]
        if questions != wanted:
            yield f"route questions {questions}, not {wanted}, in {shown}"

        items = [
            (entity, name, day)
            for day in days
            for entity, name in [("ann", random.choice(PLACES)), ("ann", "town"), ("hall", "town")]
        ]
        answers = world.truths([located(entity, name, f"ev_day_{day}") for entity, name, day in items])
        for (entity, name, day), answer in zip(items, answers):
            wanted = whereabouts(land, stays, entity, name, day + 0.125)
            if answer != wanted:
                yield f"{entity} in {name} on day {day} is {answer}, not {wanted}, in {shown}"


def travel(land, random):
    """Two stays, each a day it begins, a day it ends and a place that stands so long, and the roads of the land."""
    first, left, arrived, last = sorted(random.sample(range(1, 24), 4))
    first, last = random.choice([left, left, first]), random.choice([arrived, arrived, last])
    # One of the stays may be the very event that begins or ends a place, and both hold that instant.
    land.stay = random.choice([0, 1])
    edges = [edge for edge in land.edges() if (edge[3] > 2 if land.stay else edge[3] < 22)]
    if edges and random.random() < 0.6:
        land.tied = random.choice(edges)
        day = land.tied[3]
        if land.stay:
            first, left = sorted(random.sample(range(day), 2))
            arrived = last = day
        else:
            first = left = day
            arrived, last = sorted(random.sample(range(day + 1, 25), 2))
    if random.random() < 0.6:
        # A short trip, which a chain of roads takes longer than.
        gap = random.choice([1, 2, 3])
        if land.tied and land.stay:
            left = max(0, arrived - gap)
            first = min(first, left)
        else:
            arrived = left + gap
            last = max(last, arrived)
    stays = []
    for a, b in ((first, left), (arrived, last)):
        stays.append((a, b, random.choice([name for name in PLACES if land.stands(name, a, b)])))
    pairs = [(a, b) for a, b in itertools.combinations(PLACES, 2) if PARENTS.get(b) != a]
    roads = random.sample(pairs, random.choice([1, 2, 3, 4]))
    if random.random() < 0.5:
        # Two roads that meet between the two places, from the stay's place or one of the same town.
        middle = random.choice([name for name in PLACES if name not in (stays[0][2], stays[1][2])])
        for _, _, name in stays:
            near = random.choice(["town", "hall", "gate"] if name in ("town", *PARENTS) else [name])
            pair = tuple(sorted((near, middle), key=PLACES.index))
            if pair in pairs and pair not in roads:
                roads.append(pair)
    land.roads = [(*pair, random.choice(LENGTHS)) for pair in roads]
    return stays


def whereabouts(land, stays, entity, name, now):
    if entity == "hall":
        return "true" if land.stands("hall", now, now) else "false"
    if not land.stands(name, now, now):
        return "false"
    is_out = False
    for first, last, home in stays:
        if first < now < last:
            if land.contains(name, home, now):
                return "true"
            is_out = is_out or not land.contains(home, name, now)
        elif last < now:
            is_out = is_out or now - last < (land.needed(home, last, name, now) or 0)
        else:
            is_out = is_out or first - now < (land.needed(name, now, home, first) or 0)
    return "false" if is_out else "open"
