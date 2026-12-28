# Proofs of AKASHA-6

This page proves what [AKASHA-6](../SPEC.md) claims of every answer: that a list has one order, that pages divide it, that a timeline is a topological order, what a subset, marks and grounds say of a truth, and what `who` at a time says of someone knowing. It binds nothing and decides nothing. A sentence here that is at odds with the spec is wrong here.

## Notation

- `L` is a list of an answer and `m` the number of its entries.
- `t(e)` is the JSON text of an entry `e` in the compact form ([AKASHA-7](../../AKASHA-7/SPEC.md#text-forms)).
- `H` is the set of the histories of the view a question is asked of. It is not empty: the world allows a history, and marks that leave none refuse the question ([Marks](../SPEC.md#marks)).
- `s(e)` is the instant an event `e` starts at in a history.

## 1. The entries of a list have one order

Of [Answers](../SPEC.md#answers): a list is ordered by its entries' first field or as its row says, and entries that order leaves together by their text.

**Claim.** For a list that holds each entry once, the order is a strict total order of its entries. So the entries alone decide the list.

**Lemma.** `t(e) = t(f)` exactly when `e` and `f` are equal values. The compact form writes the members of an object in the order of their names, a number by its value in decimal with no needless zero, and each character of a string in one way. So equal values have one text. A text is read back as the value it was written from, so equal texts come from equal values. ∎

**Proof.** Let `k(e)` be what the row orders `e` by: its first field, or the fields the row names, in turn. Each is a string, a number or `null`, and the row or [Answers](../SPEC.md#answers) orders these totally: strings by code points, numbers by value, `null` first. The list puts `e` before `f` where the first of `k(e)` and `t(e)` that differs from its like in `f` is the lesser. That is a lexicographic order over total orders, so of `e` and `f` one comes first unless `k` and `t` are both equal. Then `t(e) = t(f)`, and by the lemma `e` and `f` are equal values, which the list holds once. ∎

A list whose row gives it as recorded or as asked has the order of the record or of the input. The order of `timeline` is not one of fields, and is 3. The stretches of `fit` are disjoint, so time orders them.

## 2. The pages of one size divide a list

Of [Page](../SPEC.md#page): `page` gives part of a list, `more` says how many entries follow it, and `skip` is how the rest is read.

Fix a list `L` and a `size` `n`. Page `j`, from 0, is the one with `skip` `j * n`.

**Claim.** Each entry of `L` is on exactly one page. The pages, put one after another, are `L`. A page holds `more` exactly where the next one holds an entry.

**Proof.** Number the entries from 0 to `m - 1`. Page `j` holds the entries `i` with `j * n <= i < (j + 1) * n`. Division with remainder gives each `i` one `j` and one place on page `j`, and a lesser `i` a lesser page or an earlier place on the same one. That is the first and the second part. The entries that follow page `j` are `m - (j + 1) * n` where this is above 0, and none otherwise. The answer holds `more` exactly in the first case. So `more` is on page `j` exactly where page `j + 1` holds an entry. ∎

So a reader who raises `skip` by `size` until an answer holds no `more` has read every entry once. A page says nothing of the entries it skips: the asker gave their number, and `more` counts only those that follow.

The claim is of one list, so the pages must be asked of one world, with one view and one `select`. In a world with branches it holds for the list of each branch.

## 3. `timeline` is a topological order, and one

Of [Timeline](../SPEC.md#timeline): an event that comes before another is listed before it, and the order is the same in every implementation.

For two events `e` and `f` write `e < f` where `s(e) <= s(f)` in every history and `s(e) < s(f)` in some. The list is made by steps: of the events not yet listed that no other event not yet listed comes before, the one with the least id is next.

**Lemma.** `<` is a strict partial order. No event has `s(e) < s(e)` in a history, so `e < e` never holds. Let `e < f` and `f < g`. Then `s(e) <= s(f) <= s(g)` in every history, and in one where `s(e) < s(f)` also `s(e) < s(g)`. So `e < g`. ∎

**Proof.** The events a `select` picks are finitely many. A finite set that is not empty has under a strict partial order an element no other comes before. So at each step some event may come next, and, as ids are unique, one of them has the least id. The steps therefore end with every event listed once, and each step is decided by `<` and the ids alone, so the list is one. Where `e < f`, `f` may not be next while `e` is not listed, so `e` is listed before `f`. ∎

This is a topological sort (Kahn, "Topological sorting of large networks", Communications of the ACM 5, 1962) with the least id as its choice.

**After an event that `order` puts before it.** Let `order` answer that `f` is `"after"` `e`. Then `e` ends no later than `f` starts in every history, so `s(e) <= s(f)` in every one. Either the two starts are equal in every history or `e < f`, and then `f` is listed after `e`. ∎

**After the event its `time` names.** Let the `time` of `f` hold `{"after": <id of e>}`. The id names the end of `e`, and the form is strict ([AKASHA-8](../../AKASHA-8/SPEC.md#time-forms)). So `s(e) < s(f)` in every history, and `e < f`. ∎

## 4. A subset or marks never turn a truth that is decided

Of [Items](../SPEC.md#items) and [Marks](../SPEC.md#marks).

**A subset.** Let `D` be the time constraints of the records `subset` names and of the marks. If an item is `"true"` or `"false"` over `D`, it is so over the whole view. The constraints of `D` are among those of the view, so this is [AKASHA-2, 3](../../AKASHA-2/proof/PROOF.md#3-a-truth-over-some-of-the-time-constraints-is-the-truth-in-the-world), with the marks' constraints counted among those of the world. ∎

So two subsets never give an item `"true"` and `"false"`: both would be its truth over the view, and only one holds ([AKASHA-2, 2](../../AKASHA-2/proof/PROOF.md#2-exactly-one-of-true-false-and-open-holds-and-not-turns-the-first-two-round)). And a larger subset decides what a smaller one does, the same way.

An item `"undecided"` over a subset may be any of the three over the view. A history that the subset allows and that has the proposition false may break a constraint left out.

**Marks.** Let a proposition name no mark. If it is `"true"` or `"false"` in the world, it is so with any marks that some history can place. A history with the marks placed is, but for the marks' points, a history of the world, as marks add constraints and take none away. So what holds in every history of the world holds in every one with marks. ∎

The converse does not hold. A mark after one event and before another leaves only the histories in which the first ends before the second starts. The order of two events that is `"open"` in the world is then `"before"` in the view. So a truth with marks, over a subset or not, is the view's and need not be the world's.

## 5. The grounds of `"true"` and `"false"` are minimal

Of [Grounds](../SPEC.md#grounds): the records are a subset over which the item has the same truth, found by a deletion filter.

Let the item be `"true"`. For a subset `S` of the records that add a time constraint, let `A(S)` be the histories that `S` and the marks allow, and `N(S)` those of them in which the proposition is `false`. The truth over `S` is `"true"` exactly where `N(S)` is empty.

**Claim.** The grounds `M` give the item `"true"`, and every proper subset of `M` gives it `"undecided"`.

**Proof.** If `S` is a subset of `S'`, then `A(S')` is a subset of `A(S)`, so `N(S')` is a subset of `N(S)`. The filter starts from a set over which `N` is empty, and drops a record exactly where `N` stays empty without it. This is the filter of [AKASHA-1, 1](../../AKASHA-1/proof/PROOF.md#1-the-deletion-filter-gives-a-minimal-conflicting-set-in-one-pass), with `N` in the place of `H`, and its proof uses only that the set of histories does not grow with the subset. So `N(M)` is empty, and `N(S)` is not for a proper subset `S` of `M`. Such an `S` does not give `"true"`. It does not give `"false"` either, as a history of the view is in `A(S)` and has the proposition `true`. So it gives `"undecided"`. For `"false"` the proof is the same with the two values exchanged. ∎

The grounds are a set of records whose time constraints decide the item. They are read with every effect of the view, those of records outside the grounds among them. An effect recorded later may change the item though every record of its grounds stays as it was.

## 6. What `who` at a time says of someone knowing

Of [Knowers at a time](../SPEC.md#knowers-at-a-time): `who` with `at` reads each entity as a `knows` without `entity` does.

For an entity `x` and a history `h` of `H`, let `K(x, h)` hold where, at the point of `at` or at some instant its time allows, `x` knows the event or the proposition in a stage of `x` that holds the instant. Let `T(x)` be the truth of `K(x, .)` over `H`, and `S` that of the `knows` without `entity` and without `except`, of the same thing at the same `at`.

**Claim.** (a) `S` is the truth of "some `x` has `K(x, h)`". (b) `T(x)` is the truth of that `knows` with every other entity in `except`. (c) Where the answer holds an entity with `"true"`, `S` is `"true"`. (d) Where `S` is `"false"`, the answer holds no entity.

**Proof.** In one history and at one instant the `knows` without `entity` is `true` exactly where some entity that `except` does not hold knows it in a stage that holds the instant ([AKASHA-2](../../AKASHA-2/SPEC.md)). At a time it is `true` exactly where it is so at some instant the time allows. "At some instant some entity" and "some entity at some instant" say the same, so its value in `h` is that some `x` out of `except` has `K(x, h)`. With no `except` this is (a), and with all entities but `x` in it, it is (b). For (c), `K(x, h)` holds in every `h`, and so does "some `x`". For (d), no `x` has `K(x, h)` in any `h`, so every `T(x)` is `"false"`, and the answer holds only entities whose truth is not. ∎

The converse of (c) fails. Let a statement say that someone knew, and let no way be recorded. `S` is `"true"`, but one history may have it of Ann alone and another of Bo alone. No `T(x)` is `"true"`, and the answer is empty.

## What it rests on

- [AKASHA-6](../SPEC.md): the order of lists ([Answers](../SPEC.md#answers)), `page`, `more` and `skip` ([Page](../SPEC.md#page)), the rule that lists events ([Timeline](../SPEC.md#timeline)), what a truth over a subset is ([Items](../SPEC.md#items)), the filter ([Grounds](../SPEC.md#grounds)), what marks add ([Marks](../SPEC.md#marks)), whom `who` holds at a time ([Knowers at a time](../SPEC.md#knowers-at-a-time)).
- [AKASHA-1](../../AKASHA-1/SPEC.md#acceptance): the order of two events, and that ids are unique ([Records](../../AKASHA-1/SPEC.md#records)).
- [AKASHA-2](../../AKASHA-2/SPEC.md#truth): truth across histories, and what a `knows` without `entity` says.
- [AKASHA-7](../../AKASHA-7/SPEC.md#text-forms): the compact form.
- [AKASHA-8](../../AKASHA-8/SPEC.md#time-forms): what `after` an event id places.

## Not proven

- That two implementations give equal answers in every field. The written form of a proposition that one record writes in more than one, and how a `fit` cuts its instants into stretches, are given by no rule ([Answers](../SPEC.md#answers)). For `search` nothing is claimed.
- That pages of `search` divide its hits. They do where the hits come in one order each time, and no rule asks that.
- That the `timeline` of a narrower `select` lists its events in the order a wider one gives them. It need not. Let `ev_a` come after `ev_z` and `ev_b` lie anywhere. All three are listed `ev_b`, `ev_z`, `ev_a`, and without `ev_z` the list is `ev_a`, `ev_b`.
- That grounds are the smallest set that decides an item, or the only one.
- That the two sides of the grounds of `"open"` say when the proposition is true. Each thing is given apart from the others, and how two of them depend on each other is not shown.
