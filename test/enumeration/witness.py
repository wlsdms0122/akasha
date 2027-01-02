"""Worlds told of one history: it is made first, and only what is so in it is recorded.

So the history is one of those the records allow, whatever they leave open: the records are to be accepted, no truth may
say `false` of what is so in it nor `true` of what is not, and each statement of what is so there is to be accepted as
well, up to all of them at once. This finds an engine that is too strict, which the laws of `laws.py` do not see where
its answers agree with one another. What the history makes of the records is `history.py`'s to say."""

import math

from akasha import begins, ends, person, place, statement
from history import DAY, EVER, LENGTHS, NEVER, UNVALUED, History, Stage, Unclear, as_key, named

TEXTS = ["the song", "the gate"]

# The hours the history tells of, and the one its branches part at.
LAST = 20 * DAY
FORK = 9 * DAY


def check(akasha, random):
    telling = None
    while telling is None or not telling.is_whole:
        telling = Telling(random)
    history = telling.history
    views = history.branches
    known = {}
    for _ in range(18):
        proposition = telling.proposition()
        view = random.choice(views)
        try:
            known[len(known)] = (proposition, view, history.holds(proposition, view))
        except Unclear:
            continue
    shown = f"in {history.records}"
    with akasha(history.records) as world:
        if world.refused:
            yield f"refused by {world.refused} {shown}"
            return
        yield from differing(world, known, set(), shown)
        yield from outside(world, history, shown)
        yield from knowing(world, telling, shown)
        left = list(known)
        random.shuffle(left)
        some = random.randint(1, 3)
        said = set()
        for indices in (left[:some], left[some:]):
            records = [says(f"st_{index}", *known[index]) for index in indices]
            refused, _ = world.apply(records) if records else (None, None)
            if refused:
                yield f"refuses {records} by {refused} {shown}"
                return
            said |= set(indices)
            shown = f"with {records} {shown}"
            yield from differing(world, known, said, shown)
        secret = telling.secret()
        if secret:
            refused, _ = world.apply([says("st_secret", *secret)])
            shown = f"with {secret} {shown}"
            if refused:
                yield f"refuses it by {refused} {shown}"
                return
            yield from knowing(world, telling, shown, secret)


def knowing(world, telling, shown, secret=None):
    """What `who` at a time has wrong: beside the history, which says of each entity whether it knows, and beside the
    truth of each, asked alone. It asks of what the `secret` has someone know, where one is given."""
    random = telling.random
    history = telling.history
    view = random.choice(history.branches)
    at = telling.at()
    recorded = [telling.recorded() for _ in range(6)]
    known = [held["knows"] for held in recorded if held and "knows" in held]
    known = random.choice(known or [{"event": random.choice(list(history.points))}])
    if secret:
        held, view, _ = secret
        known = held["knows"]
        at = known["at"]
    known = {key: value for key, value in known.items() if key in ("event", "that")}
    seen = {**known, **({"branch": view} if view else {})}
    whole, answer = world.ask("who", seen), world.ask("who", {**seen, "at": at})
    ways = {entry["entity"]: entry for entry in whole.pop("knowers")}
    listed = answer.pop("knowers")
    found = {entry["entity"]: entry.pop("truth") for entry in listed}
    kept = [ways.get(entry["entity"], {"entity": entry["entity"], "ways": [], "stops": []}) for entry in listed]
    for given in (whole, answer):
        given.pop("limits_reached", None)
    if (whole, kept) != (answer, listed):
        yield f"who knows {known} at {at} in {view} is {listed} beside {answer}, and {kept} beside {whole} {shown}"
    names = [record["id"] for record in history.records if record["type"] == "entity"]
    alone = [{"knows": {**known, "at": at, "except": [other for other in names if other != name]}} for name in names]
    for name, held, truth in zip(names, alone, world.truths(alone, view)):
        wanted = truth if truth in ("true", "undecided") or truth == "open" and name in ways else None
        if found.get(name) != wanted and "undecided" not in (found.get(name), truth):
            yield f"who knows {known} at {at} in {view} has {name} as {found.get(name)}, which is {truth}, {shown}"
        try:
            is_so = history.holds(held, view)
        except Unclear:
            continue
        if found.get(name) == "true" and not is_so or name in ways and name not in found and is_so:
            yield f"who knows {known} at {at} in {view} has {name} as {found.get(name)}, and {is_so} is so {shown}"


def says(id, proposition, view, is_so):
    more = {"branches": [view]} if view else {}
    return statement(id, proposition if is_so else {"not": proposition}, **more)


def differing(world, known, said, shown):
    """The truths that rule the history out, or leave open what was stated."""
    for view in {view for _, view, _ in known.values()}:
        items = [(index, held, is_so) for index, (held, seen, is_so) in known.items() if seen == view]
        for (index, held, is_so), answer in zip(items, world.truths([held for _, held, _ in items], view)):
            wanted = str(is_so).lower()
            if answer not in (wanted, "undecided") and (answer != "open" or index in said):
                yield f"{held} in {view} is {answer}, and {wanted} in the history, {shown}"


def outside(world, history, shown):
    """The ranges of the events that leave out where the history has them."""
    for id, points in history.points.items():
        answer = world.ask("record", {"id": id})
        for side, instant in zip(("start", "end"), points):
            earliest, latest = (answer[side][key] for key in ("earliest", "latest"))
            hour = math.floor(instant)
            if (earliest and hour < hours(earliest)) or (latest and hour > hours(latest)):
                yield f"the {side} of {id} lies in {answer[side]}, and at {instant} in the history, {shown}"


def hours(date):
    return (date["day"] - 1) * DAY + date["hour"]


class Telling:
    """A history made at random, and the records that tell of it."""

    def __init__(self, random):
        self.random = random
        self.history = History()
        if random.random() < 0.25:
            self.history.branches = ["left", "right"]
        # How often a date says less than the hour: each choice left open takes the solver longer.
        self.looseness = random.choice([0, 0.1, 0.4])
        self.count = 0
        self.places = {}
        self.people = {}
        self.doors = []
        # What someone may come to know or believe beside events.
        self.sayings = []
        self.is_whole = self.settle()
        if self.is_whole:
            crossed = random.sample(TELLERS, random.choice([3, 4, 5]))
            for _ in range(random.randint(4, 9)):
                random.choice(crossed)(self)

    # The world the events happen in

    def settle(self):
        """The places and the people, with what begins and ends them."""
        random = self.random
        parents = {"sea": None, "marsh": None, "dock": None}
        for index in range(random.choice([0, 1, 2, 3, 4])):
            parents[f"p{index}"] = random.choice(list(parents))
        for name in ["raft", "cart"][: random.choice([0, 1, 1, 2])]:
            parents[name] = random.choice([None, "dock", random.choice(list(parents))])
        records = [place(name, parent) for name, parent in parents.items()]
        for name, parent in parents.items():
            shape = random.choice(["always", "begins", "ends", "returns"]) if name[0] == "p" else "always"
            records += self.live(name, shape)
            for branch in self.history.branches:
                self.history.wishes[branch, name] = random.choice([None, *parents])
        self.places = parents
        shapes = ["always"] * 4 + ["begins", "ends", "returns", "returns", "travels", "travels", "splits", "merges"]
        for name in ["ann", "bob", "cid"][: random.choice([1, 2, 2, 3])]:
            records.append(person(name))
            self.people[name] = self.live(name, random.choice(shapes))
            records += self.people[name]
            self.history.picks[name] = random.choice([0, -1])
        if random.random() < 0.3:
            self.doors = random.sample(["sea", "marsh", "dock"], 2)
            a, b = self.doors
            records.append({"type": "route", "id": "door", "a": a, "b": b, "travel": {"hour": 0}})
        records += [{"type": "branch", "id": branch} for branch in self.history.branches if branch]
        records.append(self.event("ev_now", *[self.instant(6, 14)] * 2))
        for branch in self.history.branches:
            self.history.texts |= {(branch, text): random.random() < 0.5 for text in TEXTS}
            for name in self.people:
                self.history.initial[branch, name, "mood"] = random.choice([None, "glad", "sad"])
                self.history.initial[branch, name, ("ward", "dock")] = random.choice([None, UNVALUED, 1, 2])
        for name in self.people:
            for index, stage in enumerate(self.history.stages[name]):
                self.plan(name, index, stage)
        return self.history.put(*records)

    def live(self, name, shape):
        """The stages of an entity, and the events that begin and end them."""
        random = self.random
        origin = -random.randrange(8 * 30) * 8
        if shape in ("always", "begins", "ends"):
            first = self.instant(1, 8) if shape == "begins" else NEVER
            last = self.instant(12, 19) if shape == "ends" else EVER
            stages = [Stage(name, first, last, origin=origin)]
        else:
            one, two, three = sorted(self.instant(2, 14) for _ in range(3))
            stop, back = (three, one) if shape == "travels" else (one, two)
            stages = [Stage(name, NEVER, stop, origin=origin)]
            starts = [back, self.instant(one / DAY, 14)] if shape in ("splits", "merges") else [back]
            for first in starts:
                lived = random.choice([0, 0, random.randrange(99) / 2])
                stages.append(Stage(name, first, after=[stages[0]], lived=lived))
            if shape == "merges":
                for stage in stages[1:]:
                    stage.last = self.instant(15, 17)
                stages.append(Stage(name, self.instant(17, 19), after=stages[1:3]))
        self.history.stages[name] = stages
        records = []
        for index, stage in enumerate(stages):
            if stage.first != NEVER:
                stage.start = self.name("starts")
                named = [other.stop for other in stage.after]
                effect = begins(name, *([named if len(named) > 1 else named[0]] if named else []))
                if stage.lived:
                    effect["lived"] = self.span(stage.lived)
                records.append(self.event(stage.start, stage.first, stage.first + self.length(), effects=[effect]))
                self.history.meant[stage.start, "effects", 0] = index
            if stage.last != EVER:
                stage.stop = self.name("stops")
                effect = ends(name)
                if stage.start and random.random() < 0.5:
                    effect["stage"] = stage.start
                begun = stage.last - self.length()
                records.append(self.event(stage.stop, begun, stage.last, effects=[effect]))
                self.history.meant[stage.stop, "effects", 0] = index
        return records

    def plan(self, name, index, stage):
        """Where the stage goes, one place after another, alike in every branch until they part."""
        shared = None
        for branch in self.history.branches:
            stretches = [] if shared is None else [stretch for stretch in shared if stretch[1] <= FORK]
            now = max([stage.first, 0, *(last for _, last, _ in stretches)])
            now = now if shared is None else max(now, FORK)
            while now < min(stage.last, LAST):
                last = min(now + self.random.choice([6, 20, 48, 100]) - self.random.randrange(16) / 8, stage.last)
                there = self.random.choice(list(self.places))
                if any(home.holds(now, last) for home in self.history.stages[there]):
                    stretches.append((now, last, there))
                    if there in self.doors:
                        stretches.append((now, last, next(name for name in self.doors if name != there)))
                now = last + self.random.choice([0, 1, 5, 14, 40]) + self.random.randrange(1, 9) / 8
            shared = shared or stretches
            self.history.plans[branch, name, index] = stretches

    # How it is told

    def name(self, what):
        self.count += 1
        return f"ev_{what}_{self.count}"

    def instant(self, first, last):
        """An instant from the start of one day to the start of another, at times one something else happens at."""
        points = [at for points in self.history.points.values() for at in points if first * DAY <= at <= last * DAY]
        if points and self.random.random() < 0.15:
            return self.random.choice(points)
        return self.random.randrange(int(first * DAY * 8), int(last * DAY * 8) + 1) / 8

    def length(self):
        return self.random.choice([0, 0, 0.5, 3, 20.25, 30])

    def event(self, id, start, end, **more):
        self.history.points[id] = (start, end)
        return {"type": "event", "id": id, "summary": id, **self.dated(id, start, end), **more}

    def dated(self, id, start, end):
        """Fields that place the event where it is, or leave it more room."""
        random = self.random
        fields = {}
        how = random.random()
        if how < 0.75:
            fields["duration"] = self.span(end - start)
        elif how < 0.85:
            fields["end"] = self.time(end, id)
        is_free = "end" not in fields and "duration" not in fields
        if random.random() > self.looseness / 4:
            fields["time"] = self.time(start, id, end if is_free else start)
        return {key: value for key, value in fields.items() if value}

    def span(self, length):
        """A span, or a range of them, that lasts the length."""
        unit = self.random.choice(["day", "hour", "hour"])
        count = math.floor(length / LENGTHS[unit])
        if self.random.random() < 0.7:
            return {unit: count}
        least = max(0, count - self.random.choice([0, 1, 3]))
        return {"least": {unit: least}, "most": {unit: count + self.random.choice([1, 2])}}

    def time(self, instant, id=None, other=None):
        """A time that allows the instant, and the other where one is given; `None` where none was found."""
        random = self.random
        other = instant if other is None else other
        day, hour = divmod(math.floor(instant), DAY)
        exact = {"at": {"day": day + 1, "hour": hour}}
        if self.history.places(exact, other) and random.random() > self.looseness:
            return exact
        forms = [exact] + [{"at": {"day": day + 1}}] * 3 + [{"at": {"hour": hour}}]
        forms += [{"part": name} for name in ("night", "morning")]
        forms += [{"at": {"day": day + 1 - before}, "part": "night"} for before in (0, 1)]
        events = [name for name in self.history.points if name != id]
        for name in random.sample(events, min(3, len(events))):
            point = random.choice(["start", "end"])
            anchor = random.choice([name, {"event": name, "point": point}])
            forms += [{"after": anchor}, {"before": anchor}]
            for side, unit in ((side, unit) for side in ("after", "before") for unit in LENGTHS):
                at = self.history.point(anchor, "end" if side == "after" else "start")
                count = abs(math.floor(instant / LENGTHS[unit]) - math.floor(at / LENGTHS[unit]))
                if count < 60:
                    forms.append({side: anchor, "offset": {unit: count}})
                    forms.append({side: anchor, "offset": {unit: count + 1}, "ordinal": True})
                    wide = {"least": {unit: max(0, count - 1)}, "most": {unit: count + 2}}
                    forms.append({side: anchor, "offset": wide})
        forms = [form for form in forms if self.history.places(form, instant) and self.history.places(form, other)]
        if not forms:
            return None
        return random.choice(forms) if random.random() < 0.8 else random.sample(forms, min(2, len(forms)))

    def put(self, id, record, meant=(), knower=None):
        """Puts an event of one branch or of all, and forgets it where the history does not have it so. The knower, a
        name, the index of a stage and what they know as it starts, came to know that before, if no record says so."""
        random = self.random
        history = self.history
        views = history.branches
        if len(views) > 1 and random.random() < 0.6:
            record["branches"] = [random.choice(views)]
        history.meant.update({(id, *key): index for key, index in dict(meant).items()})
        held = record.get("branches", views)
        # In the one branch a reference may mean one stage, and in the other another.
        for field, place in dict(meant) if len(held) > 1 else []:
            entry = record["effects" if field == "from" else field][place]
            name = entry["from"] if field == "from" else entry.get("entity", entry.get("a"))
            if random.random() < 0.3 and (field == "from" or "stage" not in entry):
                history.meant[random.choice(views), id, field, place] = random.randrange(len(history.stages[name]))
        come = {}
        for name in self.people:
            for index, stage in enumerate(history.stages[name]):
                first = max(stage.first, history.points[id][0])
                for branch in held:
                    if random.random() < 0.2 and first <= min(stage.last, LAST):
                        at = min(first + random.choice([0, 1, 30, 100]), stage.last)
                        come[branch, "event", name, index, id] = at
        if knower:
            name, index, known = knower
            ((field, what),) = known.items()
            events = [what] if field == "of" else list(named(what))
            first = max([history.stages[name][index].first, *(history.points[event][0] for event in events)])
            # No one comes to know an event so in a branch it does not hold in.
            for branch in held if field == "that" else [view for view in held if what in history.view(view).events]:
                key = (branch, "event" if field == "of" else "that", name, index, as_key(what))
                acting = history.view(branch).acting(id, "event" if field == "of" else "that", what)
                if key not in history.came and first <= acting:
                    begun = max(first, 0)
                    come[key] = random.choice([acting, begun, (begun + acting) / 2])
        history.came.update(come)
        if history.put(record):
            return True
        for key in come:
            del history.came[key]
        del history.points[id]
        for index in range(4):
            history.presences.pop((id, index), None)
        return False

    # Whom and what it tells of

    def one(self):
        """Someone, one of their stages by index, and the stage."""
        name = self.random.choice(list(self.people))
        index = self.random.randrange(len(self.history.stages[name]))
        return name, index, self.history.stages[name][index]

    def inside(self, first, last):
        """Two instants of a stretch, in their order."""
        first, last = max(first, 0), min(last, LAST)
        if first > last:
            return None
        points = [first + self.random.randrange(int((last - first) * 8) + 1) / 8 for _ in range(2)]
        one, other = points
        return sorted(self.random.choice([points, [first, one], [other, last], [first, last], [one, one]]))

    def happens(self, name, index, stage):
        """The start and the end of an event the stage holds, and the fields that say so."""
        inside = self.inside(stage.first, stage.last)
        if inside is None:
            return None
        start, end = inside
        end = min(end, start + 60)
        # What happens to one who came during it happens at its end.
        if stage.first != NEVER and self.random.random() < 0.3:
            start = max(min(start, stage.first - self.random.choice([1, 8, 30])), 0)
        starts = {"stage": stage.start} if stage.start and self.random.random() < 0.5 else {}
        return start, end, {"entity": name, **starts}

    def saying(self):
        """Something to know, to believe or to say, one of a few that come again."""
        if len(self.sayings) < 2 or self.random.random() < 0.2:
            self.sayings.append(self.proposition(is_flat=True))
        return self.random.choice(self.sayings)

    def known(self, start):
        """An event that has begun, or a saying, true and of such events alone where one is found: the field a `learns`
        or a `uses` has for it."""
        events = [id for id, points in self.history.points.items() if points[0] <= start]
        if events and self.random.random() < 0.6:
            return {"of": self.random.choice(events)}
        for _ in range(6):
            held = self.saying()
            try:
                if set(named(held)) <= set(events) and self.history.holds(held, self.history.branches[0]):
                    break
            except Unclear:
                continue
        return {"that": held}

    def recorded(self):
        """A proposition of what some effect or use says of someone, at some time, or `None`."""
        random = self.random
        told = []
        for record in self.history.records:
            for effect in record.get("effects", []) + record.get("uses", []):
                told.append((record["id"], {"kind": "learns", **effect}))
        told = [(id, effect) for id, effect in told if effect["kind"] not in ("exists", "location")]
        if not told:
            return None
        id, effect = random.choice(told)
        if effect["kind"] == "says":
            return {"says": {"entity": effect["entity"], "that": effect["that"], "event": id}}
        at = random.choice([self.at(), {"event": id, "point": random.choice(["start", "end"])}])
        if effect["kind"] in ("attribute", "relation"):
            fields = ("kind", "entity", "key", "a", "relation", "b", "value")
            return {"fluent": {field: effect[field] for field in fields if field in effect}, "at": at}
        entity = random.choice([effect["entity"], effect["entity"], random.choice(list(self.people))])
        if effect["kind"] == "believes":
            return {"believes": {"entity": entity, "that": effect["that"], "at": at}}
        known = {"event": effect["of"]} if "of" in effect else {"that": effect["that"]}
        return {"knows": {"entity": effect.get("from", entity), **known, "at": at}}

    def secret(self):
        """That someone knows an event at the start of another, having come to so with no record, as `known` holds
        what it asks, or `None`."""
        history = self.history
        found = []
        for branch, kind, name, _, event in history.came:
            for id in history.points if kind == "event" else []:
                proposition = {"knows": {"entity": name, "event": event, "at": id}}
                try:
                    if id in history.view(branch).events and history.holds(proposition, branch):
                        found.append((proposition, branch, True))
                except Unclear:
                    continue
        return self.random.choice(found) if found else None

    # What it may be asked

    def anchor(self):
        id = self.random.choice(list(self.history.points))
        return self.random.choice([id, id, {"event": id, "point": "end"}])

    def at(self):
        """An anchor, or a time of one stretch or of many."""
        random = self.random
        if random.random() < 0.75:
            return self.anchor()
        time = self.time(self.instant(1, 19)) or {"at": {"day": 9}}
        return time if random.random() < 0.6 else [{"after": self.anchor()}, {"at": {"hour": random.randrange(24)}}]

    def proposition(self, is_flat=False):
        """A proposition of any form. A flat one holds no other one."""
        random = self.random
        recorded = self.recorded() if not is_flat and random.random() < 0.35 else None
        if recorded:
            return recorded
        name, _, stage = self.one()
        starts = {"stage": stage.start} if stage.start and random.random() < 0.4 else {}
        entity = {"entity": name, **starts}
        event = random.choice(list(self.history.points))
        other = random.choice(list(self.history.points))
        thing = random.choice([entity, entity, {"entity": random.choice(list(self.places))}])
        at = self.at()
        now = self.history.point(at) if isinstance(at, str) else self.instant(2, 18)
        age = math.floor(stage.personal(min(max(now, stage.first), stage.last)) / DAY) + random.choice([0, 0, 0, 1])
        forms = [
            {"located": {**thing, "place": random.choice(list(self.places)), "at": at}},
            {"located": {**thing, "place": random.choice(list(self.places)), "at": at}},
            {"exists": {**thing, "at": at}},
            {"age": {**entity, "value": max(age, 0), "at": at}},
            {"knows": {**entity, "event": event, "at": at}},
            {"did": {**random.choice([{}, entity, {**entity, "role": "host"}]), "event": event}},
            {"precedes": {"a": event, "b": other}},
            {"when": {"point": {"event": event, "point": "end"}, "time": self.time(self.history.points[event][1])}},
            self.elapsed(event, other),
            self.lived(name),
            {"fluent": self.fluent(name), **starts, "at": at},
            {"text": random.choice(TEXTS)},
        ]
        if not is_flat:
            forms += [
                {"knows": {**entity, "that": self.saying(), "at": at}},
                {"knows": {"event": event, "at": at, "except": random.sample(list(self.people), 1)}},
                {"believes": {**entity, "that": self.saying(), "at": at}},
                {"says": {"entity": name, "that": self.saying(), "event": event}},
                {"not": self.proposition(is_flat=True)},
            ]
        if len(self.history.branches) > 1:
            branch = random.choice(self.history.branches)
            did = {"did": {"event": event, **random.choice([{}, entity])}}
            held = did if is_flat else self.proposition(is_flat=True)
            forms.append({"in": branch, "holds": held})
        return random.choice(forms)

    def elapsed(self, a, b):
        first, last = (math.floor(self.history.point(id) / DAY) for id in (a, b))
        if last < first:
            a, b, first, last = b, a, last, first
        return {"elapsed": {"from": a, "to": b, "value": {"day": last - first + self.random.choice([0, 0, 0, 1])}}}

    def lived(self, name):
        """How much one lived between two events at which they are in the world, right more often than not."""
        points = self.history.points
        a, b = (self.random.choice(list(points)) for _ in range(2))
        read = [self.history.view(self.history.branches[0]).referent(name, points[id][0]) for id in (a, b)]
        value = {"day": 3}
        if all(read):
            one, other = (stage.personal(points[id][0]) for stage, id in zip(read, (a, b)))
            if other < one:
                a, b, one, other = b, a, other, one
            value = self.span(other - one)
        return {"lived": {"entity": name, "from": a, "to": b, "value": value}}

    def fluent(self, name):
        if self.random.random() < 0.6:
            return {"kind": "attribute", "entity": name, "key": "mood", "value": self.random.choice(["glad", "sad"])}
        value = self.random.choice([{}, {"value": 1}, {"value": 2}])
        return {"kind": "relation", "a": name, "relation": "ward", "b": "dock", **value}


# Tellers, each of which records something that is so, or that the history has room for


def visits(telling):
    """An event at a place, with those who are there, some of them for a part of it or in a room of it."""
    random = telling.random
    history = telling.history
    name, index, stage = telling.one()
    plan = history.plans[random.choice(history.branches), name, index]
    if not plan:
        return
    first, last, there = random.choice(plan)
    start, end = telling.inside(first, last) or (first, first)
    id = telling.name("visit")
    entries = []
    meant = {}
    stays = [(name, index, stage)] + [telling.one() for _ in range(random.choice([0, 0, 1, 2]))]
    for name, index, stage in {stay[:2]: stay for stay in stays}.values():
        begun, over = max(start, stage.first), min(end, stage.last)
        if begun > over:
            continue
        entry = {"entity": name}
        if begun > start or over < end or random.random() < 0.2:
            history.presences[id, len(entries)] = (begun, over)
            entry |= {"from": telling.time(begun) or {"at": {"day": 1}}, "to": telling.time(over) or {"at": {"day": 1}}}
        if stage.start and random.random() < 0.5:
            entry["stage"] = stage.start
        entry |= random.choice([{}, {}, {}, {"knows": False}, {"role": "host"}])
        meant["participants", len(entries)] = index
        entries.append(entry)
    where = {"place": there}
    kept = list(history.unlisted)
    if random.random() < 0.3:
        where["others"] = True
        history.unlisted += beyond(telling, id, random.choice([name, random.choice(list(telling.people))]))
    if random.random() < 0.2:
        entries[0]["place"] = there
        del where["place"]
        where |= random.choice([{}, {"place": random.choice(list(telling.places))}])
    if not telling.put(id, telling.event(id, start, end, participants=entries, **where), meant):
        history.unlisted = kept


def beyond(telling, id, name):
    """That someone took part in an event beyond its list, in one of their stages in each branch."""
    random = telling.random
    stages = range(len(telling.history.stages[name]))
    index = random.choice(stages)
    indices = {branch: index if random.random() < 0.7 else random.choice(stages) for branch in telling.history.branches}
    return [(id, name, indices, random.choice([None, "host"]))]


def arrives(telling):
    """Someone put where they are, by some means or in a way of their own."""
    random = telling.random
    history = telling.history
    name, index, _ = telling.one()
    plan = history.plans[random.choice(history.branches), name, index]
    if len(plan) < 2:
        return
    before = random.randrange(len(plan) - 1)
    (_, left, _), (arrived, last, there) = plan[before : before + 2]
    if left > arrived:
        return
    end = random.choice([arrived, arrived, telling.inside(arrived, last)[0]])
    start = max(left, end - random.choice([0, 0, 2, 20]))
    came = random.choice([{}, {}, {"means": "cart"}, {"way": "flown"}, {"way": "flown"}])
    effect = {"kind": "location", "entity": name, "place": there, **came}
    id = telling.name("arrives")
    telling.put(id, telling.event(id, start, end, effects=[effect]), {("effects", 0): index})


def moves(telling):
    """A place that goes to another, slowly or at once."""
    random = telling.random
    name = random.choice(list(telling.places))
    there = random.choice([other for other in telling.places if other != name])
    end = telling.instant(2, 18)
    start = end - random.choice([0, 2, 24, 50])
    way = random.choice([{}, {}, {"way": "drawn"}])
    effect = {"kind": "location", "entity": name, "place": there, **way}
    index = next((i for i, stage in enumerate(telling.history.stages[name]) if stage.holds(start, end)), 0)
    id = telling.name("moves")
    telling.put(id, telling.event(id, start, end, effects=[effect]), {("effects", 0): index})


def travels(telling):
    """A road that takes as long as someone took between two places, or less."""
    random = telling.random
    history = telling.history
    name, index, _ = telling.one()
    plan = history.plans[random.choice(history.branches), name, index]
    trips = [(a, b, c - z) for (_, z, a), (c, _, b) in zip(plan, plan[1:]) if a != b and c > z]
    if not trips:
        return
    a, b, gap = random.choice(trips)
    more = random.choice([{}, {}, {}, {"means": "cart"}])
    if random.random() < 0.25:
        more["period"] = telling.time(telling.instant(1, 19)) or {"part": "night"}
    if len(history.branches) > 1 and random.random() < 0.3:
        more["branches"] = [random.choice(history.branches)]
    id = telling.name("road").replace("ev_", "rt_")
    hours = math.floor(gap)
    for least in (hours + random.choice([0, 9]), hours, hours // 2, 1):
        span = {"day": least // DAY} if least >= DAY and random.random() < 0.3 else {"hour": least}
        if history.put({"type": "route", "id": id, "a": a, "b": b, "travel": span, **more}):
            return


def feasts(telling):
    """An event with others than those it lists, or one that everybody knows of."""
    random = telling.random
    history = telling.history
    name, index, _ = telling.one()
    plan = history.plans[random.choice(history.branches), name, index]
    if not plan:
        return
    first, last, there = random.choice(plan)
    start, end = telling.inside(first, last) or (first, first)
    id = telling.name("feast")
    kept = list(history.unlisted)
    is_open = random.random() < 0.7
    if is_open and random.random() < 0.7:
        history.unlisted += beyond(telling, id, name)
    more = {"others": True} if is_open else {"public": True}
    if not telling.put(id, telling.event(id, start, end, place=there, **more)):
        history.unlisted = kept


def learns(telling):
    """Someone who learns something, by themselves or from another, or forgets it."""
    random = telling.random
    name, index, stage = telling.one()
    happens = telling.happens(name, index, stage)
    if not happens:
        return
    start, end, entity = happens
    known = telling.known(end)
    how = random.choice([{}, {}, {"ends": True}, {"way": "a dream"}, {"lasts": {"hour": random.choice([6, 48])}}])
    if "lasts" in how and random.random() < 0.3:
        how = {"lasts": {"day": random.choice([1, 4])}}
    id = telling.name("learns")
    meant = {("effects", 0): index}
    knower = None
    if random.random() < 0.6 and "ends" not in how and "way" not in how:
        teller, other, _ = telling.one()
        if teller != name:
            known = telling.known(random.choice([start, end]))
            how["from"] = teller
            meant["from", 0] = other
            knower = (teller, other, known)
    effect = {"kind": "learns", **entity, **known, **how}
    telling.put(id, telling.event(id, start, end, effects=[effect]), meant, knower)


def uses(telling):
    """Someone who acts on what they know."""
    name, index, stage = telling.one()
    happens = telling.happens(name, index, stage)
    if happens:
        start, end, entity = happens
        id = telling.name("uses")
        known = telling.known(telling.random.choice([start, end]))
        event = telling.event(id, start, end, uses=[{**entity, **known}])
        telling.put(id, event, {("uses", 0): index}, (name, index, known))


def believes(telling):
    """Someone who comes to believe something, true or not, gives it up, or says it."""
    random = telling.random
    name, index, stage = telling.one()
    happens = telling.happens(name, index, stage)
    if not happens:
        return
    start, end, entity = happens
    kind = random.choice([{"kind": "says"}, {"kind": "believes"}, {"kind": "believes"}])
    how = random.choice([{}, {"ends": True}, {"lasts": {"hour": 30}}]) if kind["kind"] == "believes" else {}
    effect = {**kind, **entity, "that": telling.saying(), **how}
    id = telling.name("believes")
    telling.put(id, telling.event(id, start, end, effects=[effect]), {("effects", 0): index})


def feels(telling):
    """A mood or a relation that begins, ends or lasts for a while."""
    random = telling.random
    name, index, stage = telling.one()
    happens = telling.happens(name, index, stage)
    if not happens:
        return
    start, end, entity = happens
    fluent = telling.fluent(name)
    how = random.choice([{}, {"lasts": {"hour": random.choice([5, 48])}}])
    if fluent["kind"] == "relation" and random.random() < 0.3:
        how = {"ends": True}
    starts = {"stage": entity["stage"]} if "stage" in entity and fluent["kind"] == "attribute" else {}
    id = telling.name("feels")
    telling.put(id, telling.event(id, start, end, effects=[{**fluent, **starts, **how}]), {("effects", 0): index})


def states(telling):
    """A statement of something that is so."""
    history = telling.history
    held = telling.proposition()
    view = telling.random.choice(history.branches)
    try:
        is_so = history.holds(held, view)
    except Unclear:
        return
    history.put(says(telling.name("said").replace("ev_", "st_"), held, view, is_so))


TELLERS = [visits, arrives, moves, travels, feasts, learns, uses, believes, feels, states]
