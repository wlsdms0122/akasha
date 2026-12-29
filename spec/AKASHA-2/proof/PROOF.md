# Proofs of AKASHA-2

This page proves what [AKASHA-2](../SPEC.md) claims of every proposition, truth and claim: that sameness is an equivalence, that one truth of three holds, what a truth over some of the records says, and what holding a claim is. It binds nothing and decides nothing. A sentence here that is at odds with the spec is wrong here.

## Notation

- `p`, `q` are propositions, `x` an entity, `t` an instant. `h` is a history, and `h(p)` the value `p` has in it, `true` or `false`. In a world with branches all is read in one branch.
- `H` is the set of the histories the records allow. The world allows at least one, so `H` is not empty.
- `V(p)` is the set of the values `h(p)` over `H`.
- `P(a)` is the personal time of a change `a` of `x`, in the stage it counts in, one of the past of the stage of `x` in question ([AKASHA-8](../../AKASHA-8/SPEC.md#personal-time)), and `P(t)` that of the stage at the instant `t`.

## 1. Sameness of propositions is an equivalence, and two that are the same have one value in every history

Of [Propositions](../SPEC.md#propositions): two propositions are the same when they are equal once three short forms are written out.

Let `N(p)` be `p` with each short form written out: an anchor that is an id as an object with its point, a time that is one form as an array of it, and the parts of a part list that are one name as an array of it.

**`N` is a function.** The form of a value and the key it stands under say whether it is an anchor, a time, a part list, a proposition or a value of the author's ([AKASHA-1](../../AKASHA-1/SPEC.md#validation)). They also say which point an id alone names there ([AKASHA-8](../../AKASHA-8/SPEC.md#points)). Writing out one short form changes neither for any other value, and what is written out is no short form. So the order they are written out in does not matter, and `N(N(p)) = N(p)`. A value of the author's is left as it is, whatever it looks like. ∎

**Sameness is an equivalence.** Equality of JSON values ([AKASHA-1](../../AKASHA-1/SPEC.md#json-values)) is reflexive, symmetric and transitive: it is for numbers by value and for strings by code points, and by induction for arrays and objects, which are compared by what they hold. `p` and `q` are the same exactly when `N(p) = N(q)`, so sameness is the equality of the images under a function, and has the same three properties. ∎

**The same value.** Each short form means what it is written out as: an id alone names that point, one form holds exactly where the array of it alone holds, and one part is the list of that part. The value of a proposition in a history is given by its form and by the meaning of what stands in it, and where a rule compares propositions, as `says`, `knows` and `believes` do, it compares them by sameness. So by induction on how deep propositions stand in one another, `h(p) = h(N(p))` for every `h`. If `N(p) = N(q)` then `h(p) = h(q)`. ∎

So a belief that begins under one written form ends under the other. The converse does not hold: two propositions may have one value in every history and not be the same.

## 2. Exactly one of `true`, `false` and `open` holds, and `not` turns the first two round

Of [Truth](../SPEC.md#truth): the truth of a proposition across the histories.

**Exactly one.** `H` is not empty and each `h(p)` is `true` or `false`, so `V(p)` is one of three sets: `{true}`, `{false}` and `{true, false}`. The truth is `true` exactly at the first, `false` exactly at the second and `open` at the third. ∎

If `H` were empty, `p` would be `true` in every history and `false` in every history. So the claim rests on the world allowing a history.

**`not`.** `h(not p)` is the other value than `h(p)`, so `V(not p)` is `V(p)` with the two values swapped. That exchanges the first two sets and keeps the third. So `not p` is `false` where `p` is `true`, `true` where `p` is `false`, and `open` where `p` is `open`. ∎

**Statements.** `H` holds only histories in which the proposition `p` of a statement is `true` in each branch the statement holds in. So there `V(p) = {true}`: the statement is `true`, by 1 a claim of the same proposition is `true`, and a claim of `not p` is `false`. In another branch nothing of this follows. ∎

`undecided` is no fourth value. It says that an implementation has not found which of the three holds.

## 3. A truth over some of the time constraints is the truth in the world

Of the first Note under [Truth](../SPEC.md#truth): fewer time constraints allow more histories, never fewer.

Let `C` be the time constraints of the world and `D` a part of them. Let `H(D)` be the histories that meet `D`, with all the records give that is no time constraint left as it is, so that `H = H(C)`.

**Claim.** If `p` is `true` in every history of `H(D)`, it is `true` in the world. If it is `false` in every one, it is `false` in the world.

**Proof.** A history that meets every constraint of `C` meets every one of `D`, so `H` is a subset of `H(D)`. What holds in every history of `H(D)` holds in every one of `H`. ∎

`open` does not pass. Over no constraint at all the order of two dated events is `open`, and the dates decide it. Nor may more than time constraints be left out. Let one event make a man angry on day 1, another calm him on day 5, and let `p` say that he is angry on day 9. Without the effect of the second event `p` is `true`, and in the world it is `false`.

## 4. Believing is holding a claim, or having come to believe before the first change

Of [Claims](../SPEC.md#claims): the two readings the section gives, when an entity holds a claim and when it believes a proposition, agree.

Fix a history, an entity `x`, a proposition `p`, and an instant `t` at which a stage of `x` is read. The **starts** are the ends of the events with a `believes` effect of `x` without `ends` whose claim is the same as `p`. The **stops** are the ends of the events with such an effect with `ends`, and the lapses of such effects that happen ([AKASHA-5](../../AKASHA-5/SPEC.md#lapses)). Only those in the past of the stage count. Which stops give a claim up in some history, as `claims` lists them ([AKASHA-6](../../AKASHA-6/SPEC.md)), is asked of the whole line.

By the section `x` **holds** the claim of a start `a` at `t` exactly when `P(a) <= P(t)` and no stop `b` has `P(a) <= P(b) <= P(t)`: the first stop that is no earlier than the claim gives it up, one at the same instant among them.

**Claim.** `x` believes `p` at `t` exactly when `x` holds at `t` a claim that is the same as `p`, or when no start and no stop lies at or before `t` and the history has `x` come to believe `p` at or before `t` through no recorded way.

**Proof.** The three clauses that give believing are those of [AKASHA-4](../../AKASHA-4/SPEC.md#knowledge-in-one-history). Take them in turn.

- `x` holds the claim of a start `a` at `t`. Then `a` is at or before `t` and no stop lies from `a` to `t`, so the first clause gives `true`.
- `x` holds none, and some change lies at or before `t`. If a start does, a stop lies from it to `t`, else its claim would be held. So in either case there is a stop at or before `t`. Let `b` be a latest one. A start after `b` and at or before `t` would have no stop from it to `t`, and its claim would be held. So there is none, and the second clause gives `false`. A start at the personal time of `b` leaves it stopped.
- No change lies at or before `t`. No claim is held, and the third clause reads the instant the history gives. ∎

So where `x` believed `p` from the start, with no record of how, the first stop ends that belief as it ends a claim. From the first change on, believing is holding a claim and nothing else, and only another claim begins it again.

## 5. Whether a claim is held is no part of its truth

Of [Claims](../SPEC.md#claims): a claim given up is still answered, by its proposition alone.

**Claim.** In one history the value of `p` reads no start and no stop of anyone believing `p`.

**Proof.** A proposition reads believing only through a `believes` that is it or stands inside it, and such a `believes` reads the believing of the proposition `q` its `that` holds. `q` stands properly inside `p`. Writing out short forms keeps it so, and `N(q)` is a smaller value than `N(p)`. So `q` is not the same as `p`, and the starts and stops of believing `q` are not those of believing `p` (1). ∎

So `p` has one truth in a world, before the claim is given up and after. This is not a claim about two worlds. A batch that records the giving up may change the truth of `p`, since a statement about the believing then narrows the histories in another way. Let `x` come to believe that a later meeting is over before an audience starts, and let a statement say that `x` believes it when the audience starts. The claim is `open`. When a batch has `x` give the claim up at the end of the meeting, the statement leaves only the histories in which that end comes after the audience starts, and the claim is `false`.

## What it rests on

- [AKASHA-2](../SPEC.md): the forms and their sameness ([Propositions](../SPEC.md#propositions)), what a history fixes ([Truth](../SPEC.md#truth)), when a claim is held and what believing is ([Claims](../SPEC.md#claims)), which histories remain ([Statements](../SPEC.md#statements)).
- [AKASHA-1](../../AKASHA-1/SPEC.md#json-values): equality of JSON values, and what names a value's form ([Validation](../../AKASHA-1/SPEC.md#validation)).
- [AKASHA-4](../../AKASHA-4/SPEC.md#knowledge-in-one-history): the three clauses, and that a start and a stop at one personal time leave it stopped.
- [AKASHA-5](../../AKASHA-5/SPEC.md#lapses): when a lapse happens.
- [AKASHA-8](../../AKASHA-8/SPEC.md#points): the point an id alone names, and personal order.

## Not proven

- That two propositions with one value in every history are the same. They need not be, and the spec says so ([Propositions](../SPEC.md#propositions)).
- That a truth is ever decided. A truth may be given as `undecided`, and what holds of `true`, `false` and `open` here says nothing of when that is.
- That a claim keeps its truth when a batch gives it up (5).
- The reading of a set of histories as possible worlds, and of a truth as a supervaluation. That is the standard name of the definition, not a claim ([Notes](../SPEC.md#notes)).
