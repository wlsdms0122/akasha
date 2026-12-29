"""The laws a truth over histories obeys whatever the world is, with no history counted.

A truth sums up the histories the records allow, and a statement leaves those of them where its proposition is true, so
for any world and any two propositions:

- `not` turns a truth around;
- a proposition can be stated exactly where it is not `false`, and its `not` exactly where it is not `true`;
- a proposition is `true` once it is stated, and `false` once its `not` is;
- a truth is `true` or `false` where it is so both with another proposition stated and with its `not` stated, and
  `open` otherwise;
- what is so at an instant is so at a time that holds the instant;
- one nobody knew of, said to be in a place that surely exists, changes no truth;
- the order of the records changes no truth;
- a truth that is `true` or `false` over the records of one branch alone is so in the branch beside the others too;
- who took part in an event that holds in two branches is the same in both.

An engine that allows a history too many everywhere obeys most of them, as its answers agree with one another. The
strangers are for that: each makes it read where one more place is."""

from akasha import located, person, statement

TURNED = {"true": "false", "false": "true"}


def walk(akasha, random, records, asked, moments, branches=()):
    """Holds a world to the laws while it is told more of: one open proposition is stated, and then its `not`, and the
    walk goes on from one of the two. `moments` are the events to ask at, each with its day and its hour, or `None`."""
    views = list(branches) or [None]
    asked = [proposition for index, proposition in enumerate(asked) if proposition not in asked[:index]]
    with akasha(records) as world:
        if world.refused:
            return
        truths = answers(world, asked, views)
    yield from parted(records, asked, truths, views)
    for step in range(random.choice([1, 2, 3, 4])):
        settled = [key for key, value in truths.items() if value in TURNED]
        if settled:
            index, view = random.choice(settled)
            said = says(f"st_{step}", asked[index], view, truths[index, view] == "false")
            with akasha(records + [said]) as other:
                if not other.refused:
                    yield f"accepts {said}, which is false, in {records}"
        opened = [key for key, value in truths.items() if value == "open"]
        if not opened:
            break
        index, view = random.choice(opened)
        sides = []
        for is_so in (True, False):
            said = says(f"st_{step}", asked[index], view, is_so)
            with akasha(records + [said]) as other:
                if not other.refused:
                    sides.append((said, answers(other, asked, views)))
                    held = sides[-1][1][index, view]
                    if held not in (str(is_so).lower(), "undecided"):
                        yield f"{asked[index]} in {view} is {held}, once {said} is put in {records}"
                # A check looks at the stays of what is left, which no truth does.
                elif other.refused["phase"] != "checks":
                    yield f"refuses {said}, which is open, by {other.refused} in {records}"
        if len(sides) < 2:
            break
        for key, value in truths.items():
            parts = [side[key] for _, side in sides]
            wanted = parts[0] if parts[0] == parts[1] else "open"
            if value != wanted and "undecided" not in (value, *parts):
                yield f"{asked[key[0]]} in {key[1]} is {value}, {parts} by {sides[0][0]} or its not, in {records}"
        said, truths = random.choice(sides)
        records = records + [said]
        yield from parted(records, asked, truths, views)
    for line in retold(akasha, random, records, asked, truths, moments, branches):
        yield f"{line} in {records}"


def parted(records, asked, truths, views):
    """What the branches say otherwise of who took part in an event that holds in each."""
    shared = {record["id"] for record in records if record["type"] == "event" and "branches" not in record}
    for index, proposition in enumerate(asked):
        found = {truths[index, view] for view in views} - {"undecided"}
        if proposition.get("did", {}).get("event") in shared and len(found) > 1:
            yield f"{proposition} is {[truths[index, view] for view in views]} in {views}, in {records}"


def retold(akasha, random, records, asked, truths, moments, branches):
    """What differs where the same histories are told or asked in another way."""
    views = list(branches) or [None]
    with akasha(records) as world:
        turned = answers(world, [{"not": proposition} for proposition in asked], views)
        for (index, view), value in truths.items():
            if turned[index, view] != TURNED.get(value, value):
                yield f"{asked[index]} in {view} is {value} and its not {turned[index, view]}"

        wider = {index: held for index, proposition in enumerate(asked) if (held := widened(proposition, moments))}
        for view in views:
            for index, held in zip(wider, world.truths(list(wider.values()), view) if wider else []):
                value = truths[index, view]
                if (value == "true" and held in ("false", "open")) or (held == "false" and value in ("true", "open")):
                    yield f"{asked[index]} in {view} is {value} and in its hour {held}"

        at = random.choice(list(moments)) if random.random() < 0.3 else next(iter(moments))
        names = adrift(records)
        exist = [{"exists": {"entity": name, "at": at}} for name in names]
        sure = [world.truths(exist, view) for view in views] if names else []
    names = [name for index, name in enumerate(names) if {values[index] for values in sure} == {"true"}]
    strangers = [person(f"new_{name}") for name in names]
    strangers += [statement(f"st_new_{name}", located(f"new_{name}", name, at)) for name in names]

    told = [("in another order", random.sample(records, len(records)), views)]
    if strangers:
        told.append((f"with strangers at {at}", records + strangers, views))
    told += [(f"with {branch} alone", alone(records, branch), [branch]) for branch in branches]
    for how, others, seen in told:
        is_alone = seen != views
        with akasha(others) as other:
            if other.refused:
                # A time of one branch may name an event that holds only in another.
                if other.refused["phase"] != "reference":
                    yield f"refused {how} by {other.refused}"
                continue
            found = answers(other, asked, [None] if is_alone else seen)
        for (index, view), value in found.items():
            here = truths[index, seen[0] if is_alone else view]
            # One branch alone allows more histories, and holds none of the events of another.
            if is_alone and value not in TURNED:
                continue
            if value != here and "undecided" not in (value, here):
                yield f"{asked[index]} in {seen[0] if is_alone else view} is {here} and {how} {value}"


def widened(proposition, moments):
    """The proposition at the hour its event is dated to, or `None`."""
    (form, inner), *_ = proposition.items()
    if form not in ("located", "exists", "knows") or not isinstance(inner["at"], str) or not moments[inner["at"]]:
        return None
    day, hour = moments[inner["at"]]
    return {form: {**inner, "at": {"at": {"day": day, "hour": hour}}}}


def adrift(records):
    """The places that an event moves, or that lie in another."""
    moved = {effect["entity"] for record in records for effect in record.get("effects", []) if "place" in effect}
    names = [record["id"] for record in records if record.get("kind") == "place"]
    held = {record["id"] for record in records if "within" in record}
    return [name for name in names if name in moved | held]


def alone(records, branch):
    """The records that hold in the branch, as a world of one course."""
    held = [record for record in records if record["type"] != "branch" and branch in record.get("branches", [branch])]
    return [{key: value for key, value in record.items() if key != "branches"} for record in held]


def says(id, proposition, view, is_so):
    more = {"branches": [view]} if view else {}
    return statement(id, proposition if is_so else {"not": proposition}, **more)


def answers(world, asked, views):
    """The truth of each proposition in each view, by its index and the view."""
    return {(index, view): value for view in views for index, value in enumerate(world.truths(asked, view))}
