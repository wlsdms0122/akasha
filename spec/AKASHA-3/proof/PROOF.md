# Proofs of AKASHA-3

This page proves what [AKASHA-3](../SPEC.md) claims of every calendar, date, part and span and does not show in place. It binds nothing and decides nothing. Where a sentence here is at odds with the spec, the sentence here is wrong.

## Notation

- `U1`, ..., `Um` are the units of a calendar's chain, the biggest first. A unit is **after** another when it stands later in the chain. `L` is the length of a granule of `U1`.
- A **cycle** `C` is `per` = `p` granules of its `unit` `v`, a unit of the chain.
- Two granules of one unit are **alike** when they hold granules of the same numbers at every unit after it, in the same order and of the same lengths. A unit is alike when all its granules are.
- `r` is the unit of a span or of a range. A key `u` of a span holds the number `n(u)`, and a unit the span does not name holds 0. A key of 0 leaves the granule where it is: the granule 0 after the one holding *g*, with *g*'s own numbers, is *g*.

## 1. A granule's number inside its parent gives what it holds, and the calendar repeats with its first unit

**Claim.** A unit is alike, except where the unit after it is counted by an array. There two granules with the same number inside their parent are alike. The first unit is alike. Moving time by `L` carries every granule of the chain to a granule of the same unit with the same numbers inside its parents, the number of the first unit alone growing by one.

Of [The calendar record](../SPEC.md#the-calendar-record) and [Instants and granules](../SPEC.md#instants-and-granules), and of the Note that the calendar has one length per granule of the first unit.

**Proof.** By induction from the last unit, whose granules are all 1 long and hold nothing. Take `Uj` and let the claim hold for `Uj+1`.

Let `Uj+1` be counted by an integer. Every granule of `Uj` then holds the same numbers of `Uj+1`. Granules of `Uj+1` with the same number are alike, whichever case of the claim `Uj+1` is in. So `Uj` is alike.

Let `Uj+1` be counted by an array. An array stands only where the unit before has an integer `per`, so `Uj+2` is not counted by one, and `Uj+1` is alike. The granule of `Uj` numbered `first` + *i* holds as many of them as entry *i* gives. So two granules of `Uj` with the same number are alike.

`U2` is never counted by an array, as the unit before it is the first. So `U1` is alike, and all its granules have the one length `L`. They follow each other without gap, so moving by `L` carries each to the next, and what it holds to what the next holds, number by number. ∎

## 2. A cycle's granules have finitely many lengths, which come round

**Claim.** Where `v` is alike, every granule of `C` is `p` times as long as one of `v`. Otherwise let *n* be the `per` of `v`, `l(0)`, ..., `l(n-1)` the lengths of the granules of `v` by their place inside their parent, and *s* the place of the granule of `v` that `start` names. The granule of `C` that lies *k* after the one `start` begins is `S(r) = l(r) + l(r+1) + ... + l(r+p-1)` long, the places taken modulo *n* and `r = (s + k p) mod n`. These are at most `n / gcd(n, p)` lengths. Each comes again without end in both directions, so the cycle has a shortest and a longest granule.

Of [Spans](../SPEC.md#spans), where a span lasts by the shortest and the longest granule of each key, a cycle among them.

**Proof.** The first part is the definition of a cycle's granule. If `v` is not alike, the unit after it is counted by an array, so `v` has an integer `per`, *n*, and by 1 the length of a granule of `v` follows from its place among those *n*. The granule of `C` that lies *k* on begins `k p` granules of `v` after the one `start` names, so at place `(s + k p) mod n`, and is as long as the `p` granules of `v` from there. As *k* runs over the integers, `k p mod n` runs over the multiples of `gcd(n, p)` below *n*, each again and again. ∎

So the shortest granule of a cycle is not always `p` times the shortest of its unit. With civil months the quarters from January are 90, 91, 92 and 92 days long, and three shortest months are 84.

## 3. A partial date names the same granules in every granule of the first unit

**Claim.** Every granule of `U1` holds the same number *h* of the granules a partial date names, at least one, at the same places in it. The lengths from the start of one named granule to the start of the next take at most *h* values, which come round and add up to `L`. So the granules named go on without end in both directions, no two neighbours start more than `L` apart, and a bounded stretch of time meets finitely many.

Of [Instants and granules](../SPEC.md#instants-and-granules), on partial dates, and of the Note of [AKASHA-8](../../AKASHA-8/SPEC.md#notes) on windows that go on without end.

**Proof.** A partial date gives numbers inside parents and none of the first unit. By 1, moving time by `L`, forward or back, keeps those numbers. So it carries named granules to named granules, and every granule of `U1` holds the same ones.

At least one granule is named. The date's first number is held by some granule of the unit before, as a number outside every count the parent can have refuses. That granule holds a child of that number. How many children the child has follows from its number by 1, so the next number of the date, which is held to the same rule, is held there, and so on down to the date's unit. That granule lies in some granule of `U1`, so every granule of `U1` holds one.

Let the named granules in one granule of `U1` start at `o1 < ... < oh` from its start. The next start after `oi` is `o(i+1)`, and after `oh` it is `L + o1`. These *h* differences add up to `L`. ∎

## 4. A part's window is one stretch, and the windows of a part follow one another

**Claim.** The window of a part, or of a part list, in a granule of its unit is one half-open stretch of whole granules, with an instant in it. It ends no later than the window in the next granule of that unit starts.

Of [Instants and granules](../SPEC.md#instants-and-granules), on the window of a part and on part lists.

**Proof.** Let the part be of `O`, a unit or a cycle, with granules `g(k)` in order, and let its sub-unit be `w`.

*It is one stretch.* `from` and `to` lie from the first number to the last number of the granule of `O` that holds the fewest granules of `w`, so every granule of `O` holds a granule of `w` of each number. Where `from <= to` the window runs from the start of one granule of `w` in `g(k)` to the end of the same one or a later one. Where `to < from` it ends in `g(k+1)`, which there always is, as granules follow each other without end. In both cases it runs from the start of a granule of `w` to the end of one that is not earlier.

*It ends before the next starts.* Where `from <= to`, the window in `g(k)` lies in `g(k)` and the next starts in `g(k+1)`. Where `to < from`, the window in `g(k)` ends with the granule of `w` numbered `to` in `g(k+1)`, and the next starts with the one numbered `from` there, which is later.

*A part list.* Each part but the last has `from` equal to `to`, so its window is one granule of its sub-unit, the unit of the next part. So the list's window in `g(k)` is the last part's window in one granule `x(k)`, which lies in `g(k)`, and `x(k)` comes before `x(k+1)`. The last part's window in `x(k)` is one stretch. It ends no later than the window in the granule after `x(k)` starts, which is no later than the window in `x(k+1)` starts. ∎

## 5. A cycle's key places as a key of the cycle's unit does

**Claim.** The key `C` holding *n* places the granule that a key `v` holding `n p` would place in its stead, from every granule, after and before. It does not matter where the cycle's granules begin.

Of [Spans](../SPEC.md#spans), on a span that holds a cycle.

**Proof.** Let *g* lie in the granule of `v` numbered *j* inside a granule `c` of `C`, *j* from 1 to *p*. The key takes the granule of `C` that lies *n* after `c` and in it the granule of `v` numbered *j*. Every granule of `C` holds exactly *p* of `v`, so there is one, and it lies `n p` granules of `v` after the one that holds *g*. The numbers after `v` are taken in it in the same way for both keys. Before is the same with the order turned round. ∎

## 6. Where a span places a fixed number of granules on

**Claim.** Let every granule of each key, and of a cycle's `unit`, hold the same number of granules of the span's unit `r`. Then the span places the granule *n* granules of `r` after or before *g*, whatever *g* is, *n* being the sum over its keys of the number the key holds times that number.

Of [Spans](../SPEC.md#spans), the sentence that begins "So where every granule of each key".

**Proof.** By 5 a cycle's key holding *k* may be read as its `unit` holding `k p`, and a granule of the cycle holds *p* times as many granules of `r` as one of its `unit`. So let the keys be units of the chain.

Let *u* be a key and `N` the number of granules of `r` in each of its granules. If *u* is `r` the key moves by the number it holds, and `N` is 1. Otherwise *u* is alike as far down as `r`. Where the unit after *u* is counted by an integer, this is 1. Where it is counted by an array, that unit is alike by 1, so each of its granules holds one same number `M` of `r`, and `N` is `M` times each entry of the array. So the entries are equal, and again the granules of *u* are alike.

So the granule of *u* taken holds every number *g* has, none is past its parent's last, and the granule of `r` with those numbers lies as far into it as *g* lies into its own. So the key moves by exactly `N` times the number it holds. That does not depend on *g*, so the moves of the keys add up. ∎

The condition on a cycle's `unit` is needed. Let months hold 31, 30, 30 and 31 days and a season be two months, so that each season holds 61 days. A season after the first day of the second month is the first day of the fourth, 60 days on.

## 7. A range that is ordered key by key is ordered

**Claim.** Let two spans of one unit differ, and let each number of `least` be no more than the number of the same key in `most`. From every granule, `least` places a granule after it that is earlier than the one `most` places, and a granule before it that is later than the one `most` places.

Of [Alternatives considered](../SPEC.md#alternatives-considered), "A range ordered key by key".

**Proof.** A key of 0 changes nothing, so a cycle that `least` holds with a number above 0 is held by `most` as well, and by 5 both may be read as keys of the cycle's `unit`, placed before the key of that unit itself. Take the keys of the two spans together, coarsest first. Up to the first key *u* whose numbers differ, both stand at one granule. There `least` moves by fewer granules of *u* than `most`, so the granule of *u* it reaches is earlier than the one `most` reaches.

From then on each key *w* is *u* or a unit after it, and so far each step has left the granule of the step's key that `least` stands in earlier than the one `most` stands in. A granule of a unit holds whole granules of the units after it, so the granules of *w* the two stand in are different, and that of `least` is the earlier one. `least` moves by no more granules of *w* than `most`, so it stays the earlier one. After the last key, `r`, the granule `least` places is the earlier one. Before is the same with the order turned round. ∎

## 8. Whether a range is ordered is decided on finitely many granules

**Claim.** Let a range's unit `r` be a unit of the chain, and let `w` be the coarsest unit such that every unit after `w`, down to and with the range's unit `r`, is counted by an integer (`w` is `r` where `r` itself is counted by an array). Whether the range is ordered is decided by one granule of `r` for each granule of `w` inside one granule of the first unit, after and before.

Of [Spans](../SPEC.md#spans), on when a range is ordered, and of the Note on it.

A range whose unit is a cycle is outside the claim and needs no granule. Beside a cycle a span may hold only units finer than it, so both spans hold that key alone, and the range is ordered exactly where the number of `least` is less than that of `most`.

**Proof.** By 5 let the keys be units of the chain.

*One granule of the first unit is enough.* Moving time by `L` keeps every number inside its parent and the order of granules by 1, so it carries the granule a key places from *g* to the one the key places from the moved *g*. So it does for a span. The two spans place from the moved granule what they place from *g*, both moved by `L`, so the order of the two and whether they are one is the same.

*One granule of `r` for each granule of `w` is enough.* Every granule of `w` holds the same number of granules of `r`, and the same numbers of every unit between. Let *g* be the granule of `r` at place *o* inside the granule `G` of `w`, *o* from 0.

- A key that is `w` or coarser moves to a granule of `w` that follows from `G` and the key alone, since the numbers of `w` and the units before it do not depend on *o*. The numbers after `w` are never past their parent's last, so the place *o* is kept.
- A key finer than `w` moves by a fixed number of granules of `r`, by 6, as every unit after it down to `r` is counted by an integer.

A span places its coarser keys first. So from *g* it places the granule of `r` that lies *o* + *d* after the first one in `G'`, where `G'` and *d* follow from `G` and the span. For `least` and `most` this gives two granules whose distance does not hold *o*. So the order of the two, and whether they are one, is the same for every *g* in `G`. Before is the same.

There are finitely many granules of `w` in a granule of `U1`. ∎

**With `ordinal`.** [AKASHA-8](../../AKASHA-8/SPEC.md#time-forms) lowers the finest number of both spans by one. The finest key is `r` and is placed last, so both granules placed move by one granule of `r`, the same way. So the range read with `ordinal` is ordered where the range is.

## What it rests on

- The forms of units, cycles, parts and part lists, among them that an array counts a unit only where the unit before is not the first and has an integer `per`: [The calendar record](../SPEC.md#the-calendar-record).
- Granules, dates, partial dates and windows: [Instants and granules](../SPEC.md#instants-and-granules).
- How a span places a granule and when a range is ordered: [Spans](../SPEC.md#spans).
- `ordinal`: [AKASHA-8](../../AKASHA-8/SPEC.md#time-forms).

## Not proven

- That two points as far apart as a span places them are as far apart as the span lasts. It does not hold, and the spec does not say it: a month after an instant late on January 31 there are instants of February 28 less than 28 days on. An offset places a granule and a `duration` gives a length.
- That a granule of one calendar holds whole granules of another. Calendars share the clock and need not share a start.
