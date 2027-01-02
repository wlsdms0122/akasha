"""One history of a world, and what the rules of the specs make of it.

To find the histories some records allow is the work of a solver. To see whether one given history is among them, and
what is true in it, takes no search: each rule is read once, at the instants the history gives. `History.allows()` says
the first, for records that are put one after another, and `History.holds()` the second.

An instant is a number of hours from the start of day 1. All are multiples of a power of two, so no sum is rounded.

`allows` may say no of a history the records do allow, where a rule is hard to read, and `Unclear` leaves a proposition
out for the same reason. It never says yes of one they do not allow."""

import itertools
import math

NEVER, EVER = float("-inf"), float("inf")
DAY = 24
LENGTHS = {"day": DAY, "hour": 1}

CALENDAR = {
    "type": "calendar",
    "id": "cal",
    "units": [{"name": "day"}, {"name": "hour", "per": DAY, "first": 0}],
    "parts": [
        {"name": "night", "of": "day", "from": 21, "to": 3},
        {"name": "morning", "of": "day", "from": 6, "to": 11},
    ],
}
# What a relation that holds without a value has for one.
UNVALUED = "unvalued"

PARTS = {"night": (21, 28), "morning": (6, 12)}


class Unclear(Exception):
    """What this reading of the rules does not decide."""


class Stage:
    """A stretch of world time an entity is in, from `first` to `last`, and its personal time there."""

    def __init__(self, entity, first=NEVER, last=EVER, start=None, stop=None, after=(), lived=0, origin=0):
        self.entity = entity
        self.first = first
        self.last = last
        self.start = start
        self.stop = stop
        # The stages whose stops its start is `from`, and what the entity lived from there to here.
        self.after = list(after)
        self.lived = lived
        # The instant of personal time 0, for a first stage with no recorded start.
        self.origin = origin

    def holds(self, first, last=None):
        return self.first <= first and (first if last is None else last) <= self.last

    def personal(self, instant):
        if not self.after:
            return instant - (self.origin if self.first == NEVER else self.first)
        return max(stage.personal(stage.last) for stage in self.after) + self.lived + instant - self.first

    def instant(self, personal):
        """The instant at which the stage would have the personal time."""
        return personal - self.personal(0)

    def before(self):
        """The stages it continues through any number of starts."""
        found = []
        for stage in self.after:
            found += [stage, *stage.before()]
        return found


class Stay:
    def __init__(self, first, last, place, event=None, effect=None):
        self.first = first
        self.last = last
        self.place = place
        self.event = event
        # The `location` effect that gives it, `None` for a participant's or one a `within` gives.
        self.effect = effect


class History:
    """What a history gives, and the records it is held to. In a world of one course the one branch is `None`."""

    def __init__(self):
        self.records = [CALENDAR]
        self.branches = [None]
        # The start and the end of each event, and of the presence of each participant that is not there throughout.
        self.points = {}
        self.presences = {}
        self.stages = {}
        # The stage a reference means, by event, field and index, where it is not the entity's only one; by branch
        # before these where the two read another.
        self.meant = {}
        # Which stage a proposition means at an instant several hold: the first of them, or the last.
        self.picks = {}
        # Where each stage is by branch, entity and index: stretches with a place, somewhere no record names otherwise.
        # The place a place lies in by branch and entity, wherever no record puts it somewhere.
        self.plans = {}
        self.wishes = {}
        # The instants of coming to know or believe through no recorded way, by branch, kind, entity, index and what.
        self.came = {}
        # The fluents before their first change, and the texts.
        self.initial = {}
        self.texts = {}
        # Who took part beyond the lists: event, entity, the index of the stage in each branch, and role.
        self.unlisted = []
        self.reset()

    def reset(self):
        """Forgets what was worked out of the records."""
        self.views = {}

    def view(self, branch):
        if branch not in self.views:
            self.views[branch] = View(self, branch)
        return self.views[branch]

    def put(self, *records):
        """Puts the records where the history is still one of those all of them allow, and says whether it is."""
        self.records += records
        self.reset()
        try:
            if self.allows():
                return True
        except Unclear:
            pass
        del self.records[-len(records) :]
        self.reset()
        return False

    def allows(self):
        return all(self.view(branch).allows() for branch in self.branches)

    def holds(self, proposition, branch=None):
        return self.view(branch).holds(proposition)

    # Time

    def point(self, anchor, side="start"):
        if isinstance(anchor, str):
            return self.points[anchor][side == "end"]
        return self.points[anchor["event"]][anchor["point"] == "end"]

    def windows(self, form, around):
        """The stretches of instants one form of a time allows, each up to its end and not at it, those of every day
        only from a day before the first instant of `around` to a day after the last."""
        if "at" in form or "offset" in form or "part" in form:
            unit, granules = self.granules(form, around)
            for granule in granules:
                first = granule * LENGTHS[unit]
                if "part" in form:
                    opens, closes = PARTS[form["part"]]
                    yield first + opens, first + closes
                else:
                    yield first, first + LENGTHS[unit]
        elif "after" in form:
            yield self.point(form["after"], "end"), EVER
        else:
            yield NEVER, self.point(form["before"])

    def granules(self, form, around):
        """The unit of the form's granules and their numbers, from 0 for the one that begins at instant 0."""
        days = range(math.floor(min(around) / DAY) - 1, math.floor(max(around) / DAY) + 2)
        if "at" in form:
            date = form["at"]
            if "day" not in date:
                return "hour", [day * DAY + date["hour"] for day in days]
            day = date["day"] - 1
            return ("hour", [day * DAY + date["hour"]]) if "hour" in date else ("day", [day])
        if "offset" in form:
            side, sign = ("after", 1) if "after" in form else ("before", -1)
            spans = [form["offset"].get(key, form["offset"]) for key in ("least", "most")]
            ((unit, _),) = spans[0].items()
            anchor = math.floor(self.point(form[side], "end" if sign > 0 else "start") / LENGTHS[unit])
            least, most = (span[unit] - (1 if form.get("ordinal") else 0) for span in spans)
            return unit, [anchor + sign * count for count in range(least, most + 1)]
        return "day", list(days)

    def places(self, time, instant):
        """Whether the time allows the instant."""
        forms = time if isinstance(time, list) else [time]
        for form in forms:
            # What lies `after` a point is not at it.
            is_after = "after" in form and "offset" not in form
            if not any(
                first <= instant < last and not (is_after and first == instant)
                for first, last in self.windows(form, [instant])
            ):
                return False
        return True


def lasts(span, length):
    """Whether a span, or a range of them, lasts the length."""
    least, most = (span.get(key, span) for key in ("least", "most"))
    finest = "hour" if "hour" in most else "day"
    return total(least) <= length < total(most) + LENGTHS[finest]


def total(span):
    return sum(count * LENGTHS[unit] for unit, count in span.items())


def as_key(value):
    """A proposition or an event's id as a key, with each anchor that is an id alone left as it is."""
    if isinstance(value, dict):
        return tuple(sorted((key, as_key(inner)) for key, inner in value.items()))
    return tuple(map(as_key, value)) if isinstance(value, list) else value


def named(value):
    """The ids of events a proposition names."""
    if isinstance(value, dict):
        for key, inner in value.items():
            if key in ("event", "stage", "a", "b", "at", "from", "to", "after", "before", "point") and isinstance(
                inner, str
            ):
                if inner.startswith("ev_"):
                    yield inner
            yield from named(inner)
    elif isinstance(value, list):
        for inner in value:
            yield from named(inner)


def happened(proposition):
    """The event a proposition is a `did` of, itself or in a branch it names, or `None`."""
    while "in" in proposition:
        proposition = proposition["holds"]
    return proposition["did"]["event"] if "did" in proposition else None


class View:
    """The history read in one branch, over the records that hold there."""

    def __init__(self, history, branch):
        self.history = history
        self.branch = branch
        held = [record for record in history.records if branch in record.get("branches", [branch])]
        self.events = {record["id"]: record for record in held if record["type"] == "event"}
        self.routes = [record for record in held if record["type"] == "route"]
        self.statements = [record for record in held if record["type"] == "statement"]
        self.entities = {record["id"]: record for record in held if record["type"] == "entity"}
        self.locations = [name for name, record in self.entities.items() if record["kind"] == "place"]
        self.found_stays = {}
        self.found_links = {}
        self.found_changes = {}
        # What contains an entity in a stage at an instant, and the same while it is being worked out, from nothing up.
        self.settled = {}
        self.rising = None

    # Stages

    def stage(self, event, field, index, entity):
        """The stage a reference in an event means."""
        stages, meant = self.history.stages[entity], self.history.meant
        return stages[meant.get((self.branch, event, field, index), meant.get((event, field, index), 0))]

    def referent(self, entity, instant, start=None):
        """The stage that holds the instant and a proposition means there, or `None`."""
        holding = [stage for stage in self.history.stages[entity] if stage.holds(instant)]
        if start is not None:
            holding = [stage for stage in holding if stage.start == start]
        return holding[self.history.picks.get(entity, 0)] if holding else None

    def reading(self, entity, instant, start=None):
        """The stage and the personal time something known, believed or changing of the entity is read at, or `None`."""
        stage = self.referent(entity, instant, start)
        if stage:
            return stage, stage.personal(instant)
        if start is not None:
            return None
        stages = self.history.stages[entity]
        over = [stage for stage in stages if stage.last < instant]
        if not over:
            return stages[0], stages[0].personal(instant)
        ended = [stage for stage in over if not any(stage in other.before() for other in over)]
        stage = ended[self.history.picks.get(entity, 0)]
        is_continued = any(stage in other.after for other in stages)
        return stage, stage.personal(stage.last if is_continued else instant)

    def past(self, stage):
        """The stages whose changes count at an instant of the stage: a later one's come after all it holds."""
        return stage.before() + [stage]

    def stands(self, name, first, last=None):
        return any(stage.holds(first, last) for stage in self.history.stages[name])

    # Where things are

    def presence(self, event, index):
        return self.history.presences.get((event, index), self.history.points[event])

    def stays(self, entity, stage):
        """The stays of one stage."""
        if (entity, stage) not in self.found_stays:
            self.found_stays[entity, stage] = list(self.read_stays(entity, stage))
        return self.found_stays[entity, stage]

    def read_stays(self, entity, stage):
        moves = []
        for id, event in self.events.items():
            for index, entry in enumerate(event.get("participants", [])):
                there = entry.get("place", event.get("place"))
                if there and entry["entity"] == entity and self.stage(id, "participants", index, entity) is stage:
                    yield Stay(*self.presence(id, index), there, id)
            for index, effect in enumerate(event.get("effects", [])):
                if effect["kind"] == "location" and effect["entity"] == entity:
                    if self.stage(id, "effects", index, entity) is stage:
                        moves.append((*self.history.points[id], id, effect))
        if self.entities[entity]["kind"] != "place":
            for _, last, id, effect in moves:
                yield Stay(last, last, effect["place"], id, effect)
            return
        puts = [(None, stage.first, None, {"place": self.entities[entity].get("within")})] + moves
        for begun, first, id, effect in puts:
            if not effect["place"]:
                continue
            until = stage.last
            for start, end, other, _ in moves:
                follows = end == first and (id is None or (start == first and begun < first))
                if other != id and (end > first or follows):
                    until = min(until, max(first, start))
            for home in self.history.stages[effect["place"]]:
                if max(first, home.first) <= min(until, home.last):
                    yield Stay(
                        max(first, home.first), min(until, home.last), effect["place"], id, effect if id else None
                    )

    def moves(self, entity, stage):
        """The explained moves of a stage: the event, its start and its end."""
        return [
            (id, *self.history.points[id])
            for id, event in self.events.items()
            for index, effect in enumerate(event.get("effects", []))
            if effect["kind"] == "location" and effect["entity"] == entity and "way" in effect
            if self.stage(id, "effects", index, entity) is stage
        ]

    def links(self, instant):
        """By place that exists at the instant, the places it lies in by its stays, and those by its position too."""
        if instant not in self.found_links:
            standing = [name for name in self.locations if self.stands(name, instant)]
            recorded = {}
            for name in standing:
                stage = self.referent(name, instant)
                recorded[name] = {
                    stay.place for stay in self.stays(name, stage) if stay.first <= instant <= stay.last
                } - {name}
            links = dict(recorded)
            for name in standing:
                wish = self.history.wishes.get((self.branch, name))
                if wish in standing and self.is_free(name, instant) and name not in reached(links, wish):
                    links[name] = links[name] | {wish}
            self.found_links[instant] = recorded, links
        return self.found_links[instant]

    def is_free(self, name, instant):
        """Whether the place was put somewhere before the instant, and no lasting stay holds the instant."""
        lasting = [
            stay
            for stay in self.stays(name, self.referent(name, instant))
            if stay.event is None or stay.effect is not None
        ]
        return any(stay.last < instant for stay in lasting) and not any(
            stay.first <= instant <= stay.last for stay in lasting
        )

    def contains(self, container, name, instant):
        """Whether a place contains another at an instant."""
        if math.isinf(instant):
            raise Unclear
        if container == name:
            return True
        return name in self.links(instant)[1] and container in self.around(name, self.referent(name, instant), instant)

    def is_put(self, container, name, instant):
        """Whether the links lead from the place to the container, whatever the time a trip takes leaves of them."""
        if math.isinf(instant):
            raise Unclear
        links = self.links(instant)[1]
        return name in links and container in reached(links, name)

    def around(self, entity, stage, instant):
        """The places that contain the stage of the entity at the instant: the least that the rules give.

        What contains one may rest on what contains another, and that on the first. So it is read in rounds, from
        nothing up, until no round adds anything: more that contains something never leaves another with less."""
        key = (entity, stage, instant)
        if key in self.settled:
            return self.settled[key]
        if self.rising is not None:
            return self.rising.setdefault(key, set())
        self.rising = {key: set()}
        try:
            before = None
            while before != self.rising:
                before = dict(self.rising)
                for read in before:
                    self.rising[read] = self.read_around(*read)
            self.settled.update(self.rising)
        finally:
            self.rising = None
        return self.settled[key]

    def read_around(self, entity, stage, instant):
        links = self.links(instant)[1]

        def above(place):
            return {place} | self.around(place, self.referent(place, instant), instant)

        stays = [stay for stay in self.stays(entity, stage) if stay.place != entity]
        found = set()
        for stay in stays:
            if stay.first <= instant <= stay.last:
                found |= above(stay.place)
        if self.entities[entity]["kind"] == "place":
            positions = links[entity] - self.links(instant)[0][entity]
        else:
            plan = self.history.plans.get((self.branch, entity, self.history.stages[entity].index(stage)), [])
            positions = {place for first, last, place in plan if first <= instant <= last and place in links}
        for position in positions:
            for place in above(position) - found:
                if not any(self.rules_out(entity, stage, stay, place, instant) for stay in stays):
                    found.add(place)
        return found

    def rules_out(self, entity, stage, stay, place, instant):
        """Whether the stay leaves no way to be at the place at the instant."""
        if self.contains(place, stay.place, instant):
            return False
        for id, start, end in self.moves(entity, stage):
            is_before = stay.last <= start or (stay.event == id and stay.effect is None)
            is_after = stay.first >= end or (stay.event == id and stay.effect is not None)
            if (is_before and instant >= end) or (is_after and instant <= start):
                return False
        if stay.last < instant:
            return self.is_short(entity, stay.place, stay.last, place, instant)
        if instant < stay.first:
            return self.is_short(entity, place, instant, stay.place, stay.first)
        return self.is_short(entity, stay.place, instant, place, instant)

    def is_short(self, entity, start, left, end, arrived, means=None):
        """Whether the trip takes longer than there is, under either reading of a period at the trip's own ends."""
        gap = max(arrived - left, 0)
        for is_closed in (False, True):
            needed = self.travel(entity, start, left, end, arrived, means, is_closed)
            if gap == 0 if needed is None else gap < needed:
                return True
        return False

    def travel(self, entity, start, left, end, arrived, means, is_closed):
        """The travel time of a trip, `None` where there is none."""
        if any(
            self.contains(a, b, instant)
            for a, b in ((start, end), (end, start))
            for instant in (left, arrived)
            if self.stands(a, instant) and self.stands(b, instant)
        ):
            return 0
        times = []
        for wanted in {None, means}:
            leading, serving = [], []
            for route in self.routes:
                if route.get("means") != wanted or not self.is_open(route, left, arrived, is_closed):
                    continue
                for a, b in ((route["a"], route["b"]), (route["b"], route["a"])):
                    serves = total(route["travel"]) > 0 and self.is_put(a, start, left) and self.is_put(b, end, arrived)
                    leads = (self.contains(a, start, left) or self.lies(entity, a, start, left)) and (
                        self.contains(b, end, arrived) or self.lies(entity, b, end, arrived)
                    )
                    if leads:
                        leading.append(total(route["travel"]))
                    if serves:
                        serving.append(total(route["travel"]))
            if 0 in leading:
                times.append(0)
            elif serving:
                times.append(min([*leading, max(serving)]))
        return max(times, default=None)

    def lies(self, entity, name, container, instant):
        """Whether the records lead from the place to the container, and not by way of the one that goes."""
        recorded = self.links(instant)[0]
        if name not in recorded:
            return False
        without = {place: holders - {entity} for place, holders in recorded.items() if place != entity}
        return name in without and container in reached(without, name)

    def is_open(self, route, left, arrived, is_closed):
        if "period" not in route:
            return True
        if is_closed and any(self.history.places(route["period"], instant) for instant in (left, arrived)):
            return True
        return any(left < instant < arrived for instant in self.instants(route["period"], [left, arrived]))

    def goes(self, entity, stage):
        """Whether every pair of stays of the stage leaves the time to get from one to the other."""
        stays = self.stays(entity, stage)
        for one, other in itertools.combinations(stays, 2):
            first, second = sorted((one, other), key=lambda stay: (stay.first, stay.last))
            if first.last > second.first or (first.last == second.first and first.first == second.last):
                # Neither is the later one: the lesser of the two trips counts.
                trips = [(first, second), (second, first)]
                means = None
            else:
                trips = [(first, second)]
                is_next = not any(
                    stay.first >= first.last and stay.last <= second.first
                    for stay in stays
                    if stay not in (first, second)
                )
                means = second.effect.get("means") if second.effect and is_next else None
            if any(self.is_across(move, *trip) for trip in trips for move in self.moves(entity, stage)):
                continue
            if all(
                self.is_short(entity, start.place, start.last, end.place, end.first, means) for start, end in trips
            ):
                return False
        return True

    def is_across(self, move, first, second):
        """Whether an explained move lies between the two stays."""
        id, start, end = move
        is_before = first.last <= start or (first.event == id and first.effect is None)
        is_after = second.first >= end or (second.event == id and second.effect is not None)
        return is_before and is_after

    # What changes

    def changes(self, kind, entity, what):
        """The starts and the stops of what the entity knows or believes, or of one of its fluents, and the lapses
        that may stop it: each a stage, a personal time, whether it starts, and the length of a start that lapses."""
        key = (kind, entity, as_key(what))
        if key not in self.found_changes:
            self.found_changes[key] = list(self.read_changes(kind, entity, what))
        return self.found_changes[key]

    def read_changes(self, kind, entity, what):
        points = self.history.points
        if kind == "event" and what in self.events:
            for index, entry in enumerate(self.events[what].get("participants", [])):
                if entry["entity"] == entity and entry.get("knows", True):
                    stage = self.stage(what, "participants", index, entity)
                    yield stage, stage.personal(self.presence(what, index)[0]), True, None
            if self.events[what].get("public"):
                for stage in self.history.stages[entity]:
                    if stage.holds(points[what][1]):
                        yield stage, stage.personal(points[what][1]), True, None
        for id, event in self.events.items():
            for index, effect in enumerate(event.get("effects", [])):
                if effect.get("entity", effect.get("a")) != entity:
                    continue
                change = self.changed(effect, kind, what)
                if change is not None:
                    stage = self.stage(id, "effects", index, entity)
                    length = total(effect["lasts"]) if change and "lasts" in effect else None
                    yield stage, stage.personal(points[id][1]), change, length

    def changed(self, effect, kind, what):
        """Whether an effect starts what is asked about, stops it, or `None`."""
        if kind in ("event", "that") and effect["kind"] == "learns":
            if kind == "event" and "of" in effect:
                is_same = effect["of"] == what
            elif kind == "event":
                is_same = happened(effect["that"]) == what and bool(effect.get("ends"))
            else:
                is_same = "that" in effect and as_key(effect["that"]) == as_key(what)
            return not effect.get("ends") if is_same else None
        if kind == "believes" and effect["kind"] == "believes":
            return not effect.get("ends") if as_key(effect["that"]) == as_key(what) else None
        if kind == effect["kind"] == "attribute" and effect["key"] == what["key"]:
            return effect["value"] == what["value"]
        if kind == effect["kind"] == "relation":
            if (effect["relation"], effect["b"]) != (what["relation"], what["b"]):
                return None
            is_same = effect.get("value") == what.get("value")
            if effect.get("ends"):
                return False if is_same else None
            return is_same
        return None

    def value(self, kind, entity, what, stage, personal):
        """Whether it is known, believed or so at the personal time, `None` before its first change."""
        past = self.past(stage)
        changes = [change for change in self.changes(kind, entity, what) if change[0] in past]
        marks = [(at, starts) for _, at, starts, _ in changes]
        for _, at, _, length in changes:
            if length is not None and not any(at < other <= at + length for _, other, _, _ in changes):
                marks.append((at + length, False))
        marks = [mark for mark in marks if mark[0] <= personal]
        if not marks:
            return None
        # A start and a stop at one personal time leave it stopped.
        latest = max(at for at, _ in marks)
        return all(starts for at, starts in marks if at == latest)

    def came(self, kind, entity, what, stage, personal):
        """Whether the history has the entity come to know or believe it by then through no recorded way."""
        stages = self.history.stages[entity]
        for other in [stage, *stage.before()]:
            at = self.history.came.get((self.branch, kind, entity, stages.index(other), as_key(what)))
            if at is not None and other.personal(at) <= personal:
                return True
        return False

    def knows(self, entity, kind, what, stage, personal):
        if kind == "that" and not self.holds(what):
            return False
        value = self.value(kind, entity, what, stage, personal)
        if value is None:
            value = self.came(kind, entity, what, stage, personal)
        event = happened(what) if kind == "that" else None
        return value or bool(event) and self.knows(entity, "event", event, stage, personal)

    # Propositions

    def instants(self, time, around=()):
        """Instants the time allows, one in every stretch of them in which nothing changes."""
        history = self.history
        marks = {point for points in [*history.points.values(), *history.presences.values()] for point in points}
        marks |= {point for plan in history.plans.values() for first, last, _ in plan for point in (first, last)}
        marks |= set(history.came.values()) | set(around)
        personal = set()
        for stages in history.stages.values():
            for stage in stages:
                marks |= {stage.first, stage.last}
                personal |= {(stage.entity, stage.personal(mark)) for mark in marks if stage.holds(mark)}
        for event in self.events.values():
            for effect in event.get("effects", []):
                if "lasts" in effect:
                    length = total(effect["lasts"])
                    entity = effect.get("entity", effect.get("a"))
                    personal |= {(name, at + length) for name, at in personal if name == entity}
        for entity, at in personal:
            marks |= {stage.instant(at) for stage in history.stages[entity]}
        # As far from a stay as a trip takes, whether one can be there changes.
        for route in self.routes:
            length = total(route["travel"])
            marks |= {mark + way for mark in marks for way in (-length, length)}
        marks = {mark for mark in marks if not math.isinf(mark)}
        forms = time if isinstance(time, list) else [time]
        for form in forms:
            for window in history.windows(form, marks):
                marks |= {mark for mark in window if not math.isinf(mark)}
        marks = sorted(marks)
        marks = [marks[0] - 100, *marks, marks[-1] + 100]
        marks += [(a + b) / 2 for a, b in zip(marks, marks[1:])]
        return [mark for mark in marks if history.places(time, mark)]

    def holds(self, proposition):
        if "in" in proposition:
            return self.history.view(proposition["in"]).holds(proposition["holds"])
        ((form, inner),) = ((key, value) for key, value in proposition.items() if key not in ("at", "stage", "truth"))
        if form == "not":
            return not self.holds(inner)
        if form == "text":
            return proposition["truth"] if "truth" in proposition else self.history.texts[self.branch, inner]
        if form == "fluent":
            inner = {"fluent": inner, "at": proposition["at"], **pick(proposition, "stage")}
        if form in ("knows", "believes", "located", "exists", "age", "fluent"):
            if isinstance(inner["at"], str) or "event" in inner["at"]:
                return self.is_so(form, inner, self.history.point(inner["at"]))
            return any(self.is_so(form, inner, instant) for instant in self.instants(inner["at"]))
        return getattr(self, form)(**{key.replace("from", "start"): value for key, value in inner.items()})

    def is_so(self, form, inner, instant):
        """The value of a proposition at one instant."""
        start = inner.get("stage")
        if form in ("knows", "believes"):
            kind = "believes" if form == "believes" else "event" if "event" in inner else "that"
            what = inner["event"] if kind == "event" else inner["that"]
            if "entity" in inner:
                read = self.reading(inner["entity"], instant, start)
                return bool(read) and self.is_held(kind, inner["entity"], what, *read)
            others = [name for name in self.entities if name not in inner.get("except", [])]
            return any(
                stage.holds(instant) and self.is_held(kind, name, what, stage, stage.personal(instant))
                for name in others
                for stage in self.history.stages[name]
            )
        if form == "fluent":
            fluent = inner["fluent"]
            entity = fluent.get("entity", fluent.get("a"))
            read = self.reading(entity, instant, start)
            if not read:
                return False
            value = self.value(fluent["kind"], entity, fluent, *read)
            if value is not None:
                return value
            key = (self.branch, entity, fluent.get("key") or (fluent["relation"], fluent["b"]))
            return self.history.initial.get(key) == fluent.get("value", UNVALUED)
        stage = self.referent(inner["entity"], instant, start)
        if form == "exists" or not stage:
            return bool(stage)
        if form == "age":
            return stage.personal(instant) // DAY == inner["value"]
        if inner["entity"] == inner["place"]:
            return True
        return inner["place"] in self.around(inner["entity"], stage, instant)

    def is_held(self, kind, entity, what, stage, personal):
        if kind != "believes":
            return self.knows(entity, kind, what, stage, personal)
        value = self.value(kind, entity, what, stage, personal)
        return self.came(kind, entity, what, stage, personal) if value is None else value

    def did(self, event, entity=None, stage=None, role=None):
        if event not in self.events:
            return False
        if entity is None:
            return True
        took = [
            (self.stage(event, "participants", index, entity), entry.get("role"))
            for index, entry in enumerate(self.events[event].get("participants", []))
            if entry["entity"] == entity
        ]
        for id, name, indices, held in self.history.unlisted:
            if (id, name) == (event, entity):
                took.append((self.history.stages[entity][indices[self.branch]], held))
        return any(stage in (None, by.start) and role in (None, held) for by, held in took)

    def says(self, entity, that, event):
        effects = self.events[event].get("effects", []) if event in self.events else []
        return any(
            effect["kind"] == "says" and effect["entity"] == entity and as_key(effect["that"]) == as_key(that)
            for effect in effects
        )

    def lived(self, entity, start, to, value):
        ends = [self.history.point(anchor) for anchor in (start, to)]
        stages = [self.referent(entity, instant) for instant in ends]
        if not all(stages):
            return False
        first, last = (stage.personal(instant) for stage, instant in zip(stages, ends))
        return lasts(value, last - first)

    def elapsed(self, start, to, value):
        event = start if isinstance(start, dict) else {"event": start, "point": "start"}
        return self.history.places({"after": event, "offset": value}, self.history.point(to))

    def precedes(self, a, b):
        return self.history.points[a][1] <= self.history.points[b][0]

    def when(self, point, time):
        return self.history.places(time, self.history.point(point))

    # The rules a history meets

    def allows(self):
        return (
            all(self.is_timed(id, event) for id, event in self.events.items())
            and all(self.is_peopled(id, event) for id, event in self.events.items())
            and all(self.is_learned(id, event) for id, event in self.events.items())
            and self.is_placed()
            and all(self.holds(statement["holds"]) for statement in self.statements)
        )

    def is_timed(self, id, event):
        history = self.history
        start, end = history.points[id]
        placed = [start]
        if "duration" not in event and "end" not in event:
            placed.append(end)
        return (
            start <= end
            and ("time" not in event or all(history.places(event["time"], instant) for instant in placed))
            and ("duration" not in event or lasts(event["duration"], end - start))
            and ("end" not in event or history.places(event["end"], end))
        )

    def is_peopled(self, id, event):
        """Whether those at the event, and the places it is at, are there then."""
        start, end = self.history.points[id]
        if "place" in event and not self.stands(event["place"], start, end):
            return False
        for index, entry in enumerate(event.get("participants", [])):
            first, last = self.presence(id, index)
            is_inside = start <= first <= last <= end
            is_there = self.stage(id, "participants", index, entry["entity"]).holds(first, last)
            sides = [(entry.get(key), instant) for key, instant in (("from", first), ("to", last))]
            is_given = all(self.is_at(side, instant) for side, instant in sides if side is not None)
            if not (is_inside and is_there and is_given):
                return False
            if (first > start and "from" not in entry) or (last < end and "to" not in entry):
                return False
            if "place" in entry and not self.stands(entry["place"], first, last):
                return False
        for index, effect in enumerate(event.get("effects", [])):
            entity = effect.get("entity", effect.get("a"))
            if effect["kind"] != "exists" and not self.stage(id, "effects", index, entity).holds(end):
                return False
            if effect["kind"] == "location" and not self.stands(effect["place"], end):
                return False
        return True

    def is_at(self, side, instant):
        """Whether the `from` or the `to` of an entry, an anchor or a time, places the instant."""
        if isinstance(side, str) or (isinstance(side, dict) and "event" in side):
            return self.history.point(side) == instant
        return self.history.places(side, instant)

    def is_learned(self, id, event):
        """Whether what the event says is known, or comes to be, can be."""
        _, end = self.history.points[id]
        for index, effect in enumerate(event.get("effects", [])):
            if effect["kind"] != "learns" or effect.get("ends"):
                continue
            kind, what = ("event", effect["of"]) if "of" in effect else ("that", effect["that"])
            if kind == "that" and not self.holds(what):
                return False
            if "way" not in effect and not self.is_past(kind, what, end):
                return False
            if "from" in effect:
                teller = effect["from"]
                stage = self.stage(id, "from", index, teller)
                at = self.acting(id, kind, what)
                if not stage.holds(at) or not self.is_past(kind, what, at):
                    return False
                if not self.knows(teller, kind, what, stage, stage.personal(at)):
                    return False
        for index, use in enumerate(event.get("uses", [])):
            kind, what = ("event", use["of"]) if "of" in use else ("that", use["that"])
            stage = self.stage(id, "uses", index, use["entity"])
            at = self.acting(id, kind, what)
            if not stage.holds(at) or not self.is_known(use["entity"], kind, what, stage, at):
                return False
        return True

    def acting(self, id, kind, what):
        """The instant at which one who tells it or acts on it in the event knows it: the event's start, or the latest
        start of what is known, or of an event it names, inside the event."""
        start, end = self.history.points[id]
        begun = [self.history.points[event][0] for event in ([what] if kind == "event" else named(what))]
        return max([start, *(instant for instant in begun if start < instant <= end)])

    def is_known(self, entity, kind, what, stage, instant):
        """Whether the entity knows it, by itself and not by an event it is a `did` of."""
        if kind == "that" and not self.holds(what):
            return False
        personal = stage.personal(instant)
        value = self.value(kind, entity, what, stage, personal)
        return self.came(kind, entity, what, stage, personal) if value is None else value

    def is_past(self, kind, what, instant):
        """Whether what is known, or all it names, has begun by the instant."""
        events = [what] if kind == "event" else named(what)
        return all(self.history.points[event][0] <= instant for event in events)

    def is_placed(self):
        """Whether the places lie in no ring, and all that stays somewhere can get there."""
        instants = {point for points in self.history.points.values() for point in points}
        for name in self.locations:
            for stage in self.history.stages[name]:
                for stay in self.stays(name, stage):
                    instants |= {instant for instant in (stay.first, stay.last) if not math.isinf(instant)}
        for instant in instants:
            recorded, _ = self.links(instant)
            if any(name in reached(recorded, holder) for name, holders in recorded.items() for holder in holders):
                return False
        for entity in self.entities:
            for stage in self.history.stages[entity]:
                if not self.goes(entity, stage):
                    return False
        return all(self.is_there(*entry) for entry in self.history.unlisted if entry[0] in self.events)

    def is_there(self, event, entity, indices, _):
        """Whether one the event does not list in that stage was where it happened at some instant of it."""
        stage = self.history.stages[entity][indices[self.branch]]
        for at, entry in enumerate(self.events[event].get("participants", [])):
            if entry["entity"] == entity and self.stage(event, "participants", at, entity) is stage:
                return False
        start, end = self.history.points[event]
        place = self.events[event].get("place")
        for instant in (start, (start + end) / 2, end):
            if stage.holds(instant):
                if place in (None, entity) or place in self.around(entity, stage, instant):
                    return True
        return False


def reached(links, name):
    """The places the links lead to from the place, itself among them."""
    found = {name}
    left = [name]
    while left:
        for place in links.get(left.pop(), ()):
            if place not in found:
                found.add(place)
                left.append(place)
    return found


def pick(value, *keys):
    return {key: value[key] for key in keys if key in value}
