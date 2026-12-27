"""Places carried off at one instant, or left loose where the place they lie in is gone, each of which may lie in
another, and the time a trip between them takes, by means of its own or by a way that is open for a while.

Where its stays leave a place loose, it is where its position puts it. So the histories are the ways to put each
somewhere at each instant at which it is loose. In one history the least that the rules give is what contains what:
whether one place contains another may rest on whether others do, at that instant or at the one a trip leaves or
arrives. Each way is counted, so an answer that is too strict differs, and one that leaves too much open. A refusal by
the checks is held to the pairs of stays that fail in each history, with the travel time and the route it gives."""

import itertools
import math
import typing

from akasha import HOURS, ends, event, person, place, statement, truth

# The hours of the instants. Events lie within an hour, so two are at least 3 apart, and no route takes a time that lies
# within an hour of what is between two of them.
STARTS = (0, 4, 8, 12, 16)
TRAVELS = (0, 2, 6, 6, 10, 10, 14, 30)


class Stay(typing.NamedTuple):
    first: float
    last: float
    place: str
    means: str | None
    source: str


class Route(typing.NamedTuple):
    a: str
    b: str
    hours: int
    means: str | None
    # The instants of the events it is open after and before, `None` for a side without one.
    period: tuple | None


class Layout:
    """What the records fix. An instant is its index in `STARTS`."""

    def __init__(self, random):
        is_loose = random.random() < 0.5
        by_means = random.choice([0, 0.4])
        by_period = random.choice([0, 0.2, 0.6])
        self.movers = [f"m{index}" for index in range(random.choice([0, 1, 1, 2] if is_loose else [1, 2, 2, 3]))]
        # The yard is where the movers are carried to. The hut is gone at the first instant, and so holds the crate no
        # longer, which no event moves.
        self.crates = ["crate"] if is_loose else []
        self.huts = ["hut"] if is_loose else []
        self.names = self.crates + self.movers + ["h0", "h1", "yard"] + self.huts

        self.gone = 0 if is_loose else None
        self.moved = (1 if is_loose else 0) if self.movers else None
        if is_loose:
            self.asked = random.choice([[2], [2, 3]]) if len(self.movers) == 1 else [2] if self.movers else [2, 3]
        else:
            self.asked = [1] if len(self.movers) == 3 or random.random() < 0.2 else [1, 2]
        # Where the event that moves them ends within what is asked of, they come to a place, by some means.
        self.landed = 3 if by_means and not is_loose and random.random() < 0.8 else None
        self.homes = {name: random.choice(["yard", "yard", "h0"]) for name in self.movers}
        self.rides = {name: random.choice([None, "boat"]) if self.landed else None for name in self.movers}
        self.instants = sorted({self.gone, self.moved, self.landed, *self.asked} - {None})

        self.within = self.nested(random)
        # The place each is at in an event, by who and instant, and the means by which Ann came to hers.
        self.met = {}
        self.came = {}
        for name in self.movers + self.crates + ["ann"]:
            for at in self.asked:
                if random.random() < (0.45 if name == "ann" else 0.3):
                    self.met[name, at] = random.choice([other for other in self.names if other not in self.huts])
                    if name == "ann" and by_means and random.random() < 0.4:
                        self.came[at] = random.choice([None, "boat", "boat"])
        self.routes = [
            Route(
                *random.sample(self.names, 2),
                random.choice(TRAVELS),
                "boat" if random.random() < by_means else None,
                self.period(random) if random.random() < by_period else None,
            )
            for _ in range(random.choice([1, 2, 2, 3]))
        ]
        self.stays = {name: list(self.read_stays(name)) for name in self.names + ["ann"]}

    def nested(self, random):
        """The place each lies in from the start, `None` for none."""
        within = dict.fromkeys(self.names)
        if random.random() < 0.3:
            within["h1"] = "h0"
        for hut in self.huts:
            within[hut] = random.choice([None, "h0", "h1", *self.movers])
        for crate in self.crates:
            within[crate] = "hut"
        for index, name in enumerate(self.movers):
            choices = [None, "h0", "h1"]
            if within.get("hut") not in self.movers:
                choices += [*self.movers[:index] * 2, *self.crates * 2, *self.huts]
            within[name] = random.choice(choices)
        return within

    def period(self, random):
        first, last = sorted(random.choices(self.asked, k=2))
        return random.choice([(first, None), (None, last), (first, last)])

    def read_stays(self, name):
        home = self.within.get(name)
        if home:
            until = [self.moved] if name in self.movers else []
            until += [self.gone] if name in self.huts or home in self.huts else []
            yield Stay(-math.inf, min(until, default=math.inf), home, None, name)
        if name in self.movers and self.landed:
            yield Stay(self.landed, math.inf, self.homes[name], self.rides[name], "ev_moved")
        for (who, at), there in self.met.items():
            if who == name:
                yield Stay(at, at, there, self.came.get(at) if name == "ann" else None, f"ev_{at}")

    def stands(self, name, at):
        return name not in self.huts or at <= self.gone

    def is_loose(self, name, at):
        """Whether the place was put somewhere before the instant, and no lasting stay of it holds the instant."""
        if name in self.crates:
            return at > self.gone
        if name not in self.movers or self.landed and at >= self.landed:
            return False
        return at > self.moved or self.within[name] in self.huts and at > self.gone

    def records(self):
        yield HOURS
        yield person("ann")
        for name, home in self.within.items():
            yield place(name, home)
        if self.huts:
            yield from instant("ev_gone", self.gone, effects=[ends("hut")])
        if self.movers:
            effects = [came(name, self.homes[name], self.rides[name]) for name in self.movers]
            until = {"day": 1, "hour": STARTS[self.landed]} if self.landed else {"day": 20, "hour": 0}
            moves = event("ev_moved", 1, STARTS[self.moved], effects=effects)
            del moves["duration"]
            yield {**moves, "end": {"at": until}}
        for at in self.asked:
            there = {who: there for (who, when), there in self.met.items() if when == at}
            effects = [came("ann", there.pop("ann"), self.came[at])] if at in self.came else []
            participants = [{"entity": who, "place": other} for who, other in there.items()]
            yield from instant(f"ev_{at}", at, effects=effects, participants=participants)
        for index, (a, b, hours, means, period) in enumerate(self.routes):
            route = {"type": "route", "id": f"rt_{index}", "a": a, "b": b, "travel": {"hour": hours}}
            if means:
                route["means"] = means
            if period:
                sides = zip(("after", "before"), period)
                route["period"] = [{side: f"ev_{at}"} for side, at in sides if at is not None]
            yield route

    def histories(self):
        """Each way to put the loose places that leaves none inside itself."""
        slots = [(name, at) for at in self.instants for name in self.names if self.is_loose(name, at)]
        choices = [
            [None, *(other for other in self.names if other != name and self.stands(other, at))] for name, at in slots
        ]
        for chosen in itertools.product(*choices):
            positions = {slot: there for slot, there in zip(slots, chosen) if there}
            recorded = {at: self.links(at, {}) for at in self.instants}
            links = {at: self.links(at, positions) for at in self.instants}
            if not any(name in reached(links[at], links[at][name]) for at in self.instants for name in self.names):
                yield History(self, positions, recorded, links)

    def links(self, at, positions):
        """By place, the places its stays at the instant put it in, and its position there."""
        return {
            name: {
                stay.place
                for stay in self.stays[name]
                if stay.first <= at <= stay.last and stay.place != name and self.stands(name, at)
            }
            | ({positions[name, at]} if (name, at) in positions else set())
            for name in self.names
        }


class History:
    """What contains what where the loose places are at `positions`: triples of the one contained, the other and when."""

    def __init__(self, layout, positions, recorded, links):
        self.layout = layout
        self.recorded = recorded
        self.above = {(name, at): reached(links[at], [name]) for at in layout.instants for name in layout.names}
        # The least set the rules give, read in rounds from nothing up.
        self.contained = None
        found = set()
        while found != self.contained:
            self.contained = found
            found = {
                (name, other, at)
                for at in layout.instants
                for name in layout.names
                if layout.stands(name, at)
                for other in self.around(name, at, positions.get((name, at)))
            }
        # The sets of places Ann may be in at each instant asked of. Her position at one bounds none at another.
        self.whereabouts = {
            at: {
                frozenset(self.around("ann", at, home))
                for home in [None, *(name for name in layout.names if layout.stands(name, at))]
            }
            for at in layout.asked
        }

    def contains(self, container, name, at):
        if container == name:
            return self.layout.stands(name, at)
        return (name, container, at) in self.contained

    def around(self, name, at, position):
        """The places that contain the one named at the instant, by what `contained` gives of the others."""
        others = [other for other in self.layout.names if other != name]
        stays = [stay for stay in self.layout.stays[name] if stay.place != name]
        found = {
            other
            for stay in stays
            if stay.first <= at <= stay.last
            for other in others
            if self.contains(other, stay.place, at)
        }
        if position:
            found |= {
                other
                for other in others
                if other not in found
                and self.contains(other, position, at)
                and not any(self.rules_out(name, stay, other, at) for stay in stays)
            }
        return found

    def rules_out(self, name, stay, other, at):
        """Whether the stay leaves no way to be at the other place at the instant."""
        if self.contains(other, stay.place, at):
            return False
        if stay.first < at:
            left = min(stay.last, at)
            return is_short(self.trip(name, stay.place, left, other, at)[0], left, at)
        needed, _ = self.trip(name, other, at, stay.place, stay.first, self.means(name, at, stay))
        return is_short(needed, at, stay.first)

    def means(self, name, left, stay, start=None):
        """The means of the trip to the stay that leaves at an instant, or at the end of the stay `start`."""
        between = [
            other
            for other in self.layout.stays[name]
            if other not in (stay, start) and left <= other.first and other.last <= stay.first
        ]
        return None if between else stay.means

    def trip(self, name, start, left, end, arrived, means=None):
        """The travel time of a trip, `None` where there is none, and the routes that give it."""
        if any(self.contains(a, b, at) for a, b in ((start, end), (end, start)) for at in (left, arrived)):
            return 0, set()
        given = []
        for kind in {None, means}:
            leading, serving = set(), set()
            for index, route in enumerate(self.layout.routes):
                if route.means != kind or not is_open(route.period, left, arrived):
                    continue
                for a, b in ((route.a, route.b), (route.b, route.a)):
                    if self.is_near(name, a, start, left) and self.is_near(name, b, end, arrived):
                        leading.add((route.hours, index))
                    if route.hours and a in self.above[start, left] and b in self.above[end, arrived]:
                        serving.add((route.hours, index))
            if any(hours == 0 for hours, _ in leading):
                given.append((0, {index for hours, index in leading if hours == 0}))
            elif serving:
                most = max(serving)[0]
                needed = min([most, *(hours for hours, _ in leading)])
                giving = leading | serving if needed == most else leading
                given.append((needed, {index for hours, index in giving if hours == needed}))
        needed = max((hours for hours, _ in given), default=None)
        return needed, {index for hours, indices in given if hours == needed for index in indices}

    def is_near(self, name, other, end, at):
        """Whether a place of a route contains the end of a trip, or the records have it lie in it, not by the goer."""
        if self.contains(other, end, at):
            return True
        links = {below: above - {name} for below, above in self.recorded[at].items() if below != name}
        return other != name and self.layout.stands(other, at) and end in reached(links, [other])

    def failures(self):
        """The pairs of stays with less time between them than the trip takes, with that time and its routes."""
        for name, stays in self.layout.stays.items():
            for one, other in itertools.combinations(sorted(stays), 2):
                if one.last <= other.first:
                    means = self.means(name, one.last, other, one)
                    needed, giving = self.trip(name, one.place, one.last, other.place, other.first, means)
                    if is_short(needed, one.last, other.first):
                        yield (name, *sorted((one.source, other.source))), needed or 0, giving


def check(akasha, random):
    layout = Layout(random)
    histories = list(layout.histories())
    told = random.choice(histories) if histories else None
    asked = [
        (name, other, at)
        for at in layout.asked
        for name in layout.crates + layout.movers + ["ann"]
        for other in layout.names
        if name != other
    ]
    facts = []
    if told:
        homes = {at: random.choice(sorted(map(sorted, found))) for at, found in told.whereabouts.items()}
        for name, other, at in random.sample(asked, random.choice([0, 1, 1, 2, 3])):
            is_there = other in homes[at] if name == "ann" else (name, other, at) in told.contained
            facts.append(((name, other, at), is_there if random.random() < 0.85 else not is_there))
    shown = f"{layout.within} {layout.met} {layout.came} {layout.homes} {layout.rides} {layout.routes} {facts}"

    with akasha(list(layout.records())) as world:
        yield from (f"{line} in {shown}" for line in compared(histories, world.refused))
        if world.refused or not histories:
            return
        left = [history for history in histories if values(history, facts)]
        if facts:
            said = [located(*pair) if value else {"not": located(*pair)} for pair, value in facts]
            refused, _ = world.apply([statement(f"st_{index}", holds) for index, holds in enumerate(said)])
            yield from (f"{line} in {shown}" for line in compared(left, refused))
            if refused or not left:
                return
        asked_of = random.sample(asked, min(12, len(asked)))
        for pair, answer in zip(asked_of, world.truths([located(*pair) for pair in asked_of])):
            wanted = truth(set().union(*(values(history, facts, pair) for history in left)))
            if answer != wanted:
                yield f"{pair[0]} in {pair[1]} at {pair[2]} is {answer}, not {wanted}, in {shown}"


def values(history, facts, asked=None):
    """The values `asked` has in the history over the whereabouts of Ann that the facts leave, none where they fail.

    With nothing asked, whether the facts hold in the history at all."""
    if any((pair in history.contained) != value for pair, value in facts if pair[0] != "ann"):
        return set()
    left = {
        at: [
            found
            for found in whereabouts
            if all((other in found) == value for (name, other, when), value in facts if (name, when) == ("ann", at))
        ]
        for at, whereabouts in history.whereabouts.items()
    }
    if not all(left.values()):
        return set()
    if asked and asked[0] == "ann":
        return {asked[1] in found for found in left[asked[2]]}
    return {asked in history.contained}


def compared(histories, refused):
    """The lines of what a refusal, or an acceptance, says that does not follow from the histories left."""
    if not histories:
        if not refused:
            yield "accepted with no history"
        elif refused["phase"] == "checks":
            yield "refused by the checks with no history"
        return
    if refused and refused["phase"] != "checks":
        yield f"refused with {len(histories)} histories by {refused}"
        return
    # Each pair that fails in every history, with the least time it needs over them and the routes that give that.
    failing = {}
    for history in histories:
        for pair, needed, giving in history.failures():
            failing.setdefault(pair, []).append((needed, giving))
    wanted = {}
    for (name, *stays), found in failing.items():
        if len(found) == len(histories):
            least = min(needed for needed, _ in found)
            giving = set().union(*(giving for needed, giving in found if needed == least))
            wanted[name, *stays] = (least, f"rt_{min(giving)}" if giving else None)
    given = {
        (reason["entity"], *reason["stays"]): (reason["needed"], reason["route"])
        for reason in (refused["reasons"] if refused else [])
    }
    if given != wanted:
        yield f"the checks give {given}, not {wanted}"


def is_short(needed, left, arrived):
    """Whether a trip that takes so long has less time than that, or no time at all where there is no travel time."""
    if left == arrived:
        return needed != 0
    return needed is not None and STARTS[arrived] - STARTS[left] < needed


def is_open(period, left, arrived):
    """Whether an instant the period allows lies between the two."""
    if period is None:
        return True
    after, before = period
    return max(left, left if after is None else after) < min(arrived, arrived if before is None else before)


def instant(id, at, **more):
    """An event that ends as it starts, so where each place is there is asked of at one instant."""
    yield event(id, 1, STARTS[at], **{field: value for field, value in more.items() if value})
    yield statement(f"st_{id}", {"precedes": {"a": id, "b": id}})


def came(entity, home, means):
    return {"kind": "location", "entity": entity, "place": home, **({"means": means} if means else {})}


def located(entity, container, at):
    return {"located": {"entity": entity, "place": container, "at": {"event": f"ev_{at}", "point": "start"}}}


def reached(links, names):
    """The places the links lead to from the ones named, themselves among them."""
    found = set(names)
    left = list(names)
    while left:
        for upper in links.get(left.pop(), ()):
            if upper not in found:
                found.add(upper)
                left.append(upper)
    return found
