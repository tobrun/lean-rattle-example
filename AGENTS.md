# Agent instructions

This repository proves its checkout pricing against a human-approved specification, in Rattle.

## What you may change

- `checkout/` - the production implementation, its contracts and its proofs.
- `cli/` - the program around it.
- `tests/` and `walkthrough/` - tests and the walkthrough.

## What you may not change

- `approved/` - the types and the approved business rules.
- `gate/` - the contract that the shipped code has to meet.
- `MODULE.bazel`, `.bazelrc`, `.bazelversion`, `.github/` and `scripts/` - the pipeline itself.

These files are human-owned.
If a goal stays open, the implementation is wrong or the proof is incomplete.
Fix the implementation, its contract, or the proof.
Never weaken a rule, add `proved = False`, `unproved` or `axioms`, or add a `requires` to `checkout` to get a green build.
If you believe the spec itself is wrong, stop and ask a human.

## The loop

1. Change the code in `checkout/src/lib.rt`. Its contracts are part of it, so there is no model to update.
2. Run `make dev`. It names each open goal, its line, and the facts that you may use.
3. If a goal is false, fix the code. If it is true, strengthen the invariant in `checkout/proofs/Invariants.antt` or add a lemma to `checkout/proofs/Lib.antt`.
4. Run `make verify`. Only a build gives a verdict.

An open goal is information about the implementation, so read it before changing anything.

Rattle's own guide is `.rattle/rattle/docs/GUIDE.md`, and `.rattle/skills/` has its agent skills.
