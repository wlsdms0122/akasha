"""A ship moved from place to place by events that may overlap, and where it is between them.

Each move lasts from one date to another. It puts the ship at a place from its end on, until a move that starts
later, or one that began before it ended and ends after it, takes the ship away. Some moves begin at the very
instant another ends, and some of those take no time."""

from akasha import HOURS, event, located, place, statement


def check(akasha, random):
    is_nested = random.random() < 0.5
    names = ["p0", "p1", "p2"]
    parents = {"p1": "p0"} if is_nested else {}
    home = random.choice([None, "p0"])
    days = random.sample(range(2, 60), 14)
    moves = [(*sorted((days.pop(), days.pop())), random.choice(names)) for _ in range(random.randint(1, 4))]
    met = meet(moves, random) if len(moves) > 1 and random.random() < 0.6 else []

    records = [HOURS, place("ship", home)] + [place(name, parents.get(name)) for name in names]
    for index, (first, last, name) in enumerate(moves):
        effect = {"kind": "location", "entity": "ship", "place": name}
        records.append(event(f"ev_move_{index}", first, hours=int(24 * (last - first)), effects=[effect]))
    records += [event(f"ev_day_{day}", day) for day in days]
    records += [statement(f"st_{index}", holds) for index, holds in enumerate(met)]
    stays = [stay(index, moves) for index in range(len(moves))]
    stays.append((float("-inf"), min(first for first, _, _ in moves), home))
    shown = f"{parents} from {home} moves {moves}"

    def holds(name):
        return {name, parents.get(name)} - {None}

    # Two stays that share an instant put the ship in two places, neither in the other.
    is_torn = any(
        a and b and a not in holds(b) and b not in holds(a) and max(first, start) <= min(last, stop)
        for index, (first, last, a) in enumerate(stays)
        for start, stop, b in stays[:index]
    )
    with akasha(records) as world:
        if bool(world.refused) != is_torn:
            yield f"{'refused' if world.refused else 'accepted'}, in {shown}"
        if world.refused or is_torn:
            return
        asked = [(day, name) for day in days for name in names]
        for (day, name), answer in zip(asked, world.truths([located("ship", b, f"ev_day_{a}") for a, b in asked])):
            held = [there for first, last, there in stays if first < day < last]
            wanted = "open"
            if any(held):
                wanted = str(any(name in holds(there) for there in held if there)).lower()
            elif held:
                wanted = "false"
            if answer != wanted:
                yield f"in {name} on day {day} is {answer}, not {wanted}, in {shown}"


def meet(moves, random):
    """Makes one move start at the instant another ends; one of the two, or both, may take no time. Gives the
    propositions that say so, as a date gives an hour and not an instant."""
    one, other = random.sample(range(len(moves)), 2)
    _, last, name = moves[one]
    ids = [f"ev_move_{one}", f"ev_move_{other}"]
    if random.random() < 0.3:
        moves[one] = (last, last, name)
        moves[other] = (last, last, moves[other][2])
        return [{"precedes": {"a": a, "b": b}} for a in ids for b in ids]
    # Half a day later is a time no other move ends at: two ends in one hour are not at one instant in every history.
    moves[other] = (last, random.choice([last, max(last + 0.5, moves[other][1])]), moves[other][2])
    start, stop = ({"event": id, "point": point} for id, point in zip(ids[::-1], ("start", "end")))
    met = [{"precedes": {"a": ids[0], "b": ids[1]}}, {"not": {"when": {"point": start, "time": {"after": stop}}}}]
    for index, id in ((one, ids[0]), (other, ids[1])):
        if moves[index][0] == moves[index][1]:
            met.append({"precedes": {"a": id, "b": id}})
    return met


def stay(index, moves):
    """From when and until when the move keeps the ship at its place."""
    first, last, name = moves[index]
    later = [
        max(last, start)
        for other, (start, stop, _) in enumerate(moves)
        if other != index and (stop > last or start >= last > first)
    ]
    return last, min(later, default=float("inf")), name
