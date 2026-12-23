# Rattle verification in an agentic engineering loop

The same example as [lean-verification-example](https://github.com/tobrun/lean-verification-example), rebuilt in [Rattle](https://github.com/anthropics/rattle), Anthropic's Rust-like language with built-in proofs.

An agent implements a feature.
A human-approved specification says what "correct" means.
The agent has to prove that its code meets the specification, and it cannot edit the specification to make the proof pass.

The difference is what the proof is about.
In the Lean example it is about a hand-written model of the Python that ships.
Here it is about the code that ships.

> Rattle is an unmaintained research preview with known holes, and Anthropic advises against production use.
> Treat this example the same way.

## The scenario

The coding agent is handed this issue (`docs/issue.md`):

> Add support for stacking multiple discount coupons during checkout.
> Discounts can be combined, but they must never result in a negative order total, exceed 50% of the original product price, or apply to shipping costs.

## Lean and Rattle side by side

| | Lean example | This example |
| --- | --- | --- |
| Production code | Python | Rattle |
| What is proven | A Lean model of the Python | The production code itself |
| Link from proof to production | Differential tests on thousands of inputs | None needed: the contract is on the function |
| Files to keep in sync | Python and Lean model | None |
| Integers | Unbounded | Fixed width, so the absence of overflow is proven too |
| Panics and endless loops | Not covered for the Python | Ruled out by `#[total]` |
| Hand-written proof | Two short theorems | One loop invariant |
| Setup | Install elan, build in minutes | Bootstrap a compiler for hours |
| Platform | Anywhere Lean runs | x86-64 Linux with AVX2 |

## Step 1: the human writes the spec

`approved/specs/Lib.antt` states the rules, in AnTT, Rattle's proof language:

```antt
abbrev pub AddsUp : Order → Receipt → Type 0
AddsUp order receipt =
    (receipt.discount + receipt.product_total ≡ order.product_price)
    × (receipt.total ≡ receipt.product_total + receipt.shipping)

abbrev pub WithinCap : Order → Receipt → Type 0
WithinCap order receipt = 2 * receipt.discount ≤ order.product_price

abbrev pub ShippingUntouched : Order → Receipt → Type 0
ShippingUntouched order receipt = receipt.shipping ≡ order.shipping
```

The Lean spec has five rules and this one has three.
The other two, that the total and the discount are never negative, are carried by the types: a `u32` cannot be negative.
That moves a risk instead of removing it, because subtraction of natural numbers stops at 0 and could hide a bug.
So the rules only add, and never subtract.

Coupon values are deliberately unconstrained.
The rules must hold for a 900% coupon and for a coupon worth minus five dollars.

## Step 2: the human writes the gate

`gate/src/lib.rt` is the only checkout that the program uses.
It adds nothing to the agent's code but the approved contract:

```rattle
#[total]
pub fn checkout(order: Order, coupons: &[Coupon]) -> Receipt
    ensures adds_up { rules.AddsUp order result }
    ensures within_cap { rules.WithinCap order result }
    ensures shipping_untouched { rules.ShippingUntouched order result }
{
    checkout::checkout(order, coupons)
}
```

It has no `requires`, so no order and no list of coupons is excluded.

## Step 3: the agent implements and proves

`checkout/src/lib.rt` is ordinary code with contracts:

```rattle
#[total]
fn requested_discount(product_price: u32, coupons: &[Coupon]) -> i128
    ensures { result ≡ specs.requested product_price coupons.now }
{
    let mut requested: i128 = 0;
    for &coupon in coupons {
        requested += coupon_value(product_price, coupon) as i128;
    }
    requested
}
```

Every `+`, `*`, `-` and `as` in it is a proof obligation.
Change that `i128` to an `i64` and the build fails, since enough extreme coupons would overflow it:

```text
goal overflow_add-requested, line 37 : InRange (int_sort i64) (loop-coupon.requested +ℤ coupon_value.result)
```

The Python never had this problem, and the Lean model could not have found it.

The only proof written by hand is the loop's invariant, in `checkout/proofs/Invariants.antt`.
It says that the sum so far plus what is left equals the whole, and that the sum still has room.
Rattle's default tactic closes every other goal.

## Step 4: the attempt that failed

As in the Lean example, the first attempt read "must not exceed 50%" as a limit on each coupon.
It lives in `walkthrough/attempt_1/`, and it is fine Rattle code: safe, total, and with an honest contract.
`make demo-failure` asks the gate to accept it:

```text
error: `checkout` has goals that its tactic doesn't prove
  --> walkthrough/attempt_1/gate/src/lib.rt:10:1
    goal returns-clause-within_cap, line 15 : ⟦rules.WithinCap order result⟧
```

Only the 50% rule stays open, and the other rules are proven.
An open goal could also mean a weak proof, so `walkthrough/attempt_1/proofs/Lib.antt` settles it.
It is a machine-checked proof that two 40% coupons on an order of 100.00 break the rule.

## Step 5: the same answers as Lean

The proof does not need differential tests, but the port does.
`tests/lean_answers.txt` has what the Lean example's verified model answered to 5,000 generated requests, hostile ones included.
`make verify` checks that the Rattle program gives the same 5,000 receipts.

`checkout/src/tests.rt` has the example tests, which pin down what should happen and not only what must never happen.

## Can the agent cheat?

Each of these was tried against the gate, and each build failed:

| Attempt | Refused because |
| --- | --- |
| `proved = False` on `checkout` | A proved crate can't depend on an unproved one |
| Add `requires` to `checkout` | The gate can't prove it for every input |
| Remove `#[total]` | The gate promises to return and not to panic |
| Remove the cap and its clause | The gate's `within_cap` stays open |
| Leave a hole `?` in a proof | A build accepts no holes |
| Declare an axiom, or list one | The gate's Bazel file allows none |

What remains is editing the human-owned files.
`.github/CODEOWNERS` assigns them to a human, and the `spec-guard` CI job fails a pull request that touches them until a maintainer applies the `spec-change-approved` label.
Code ownership only binds once branch protection requires code owner review.

`cli/` is not behind that boundary, so review that it still calls `gate::checkout`.

## Run it

You need x86-64 Linux with AVX2, 32 GiB of memory, git, make, gcc, [rustup](https://rustup.rs) and [Bazelisk](https://bazel.build/install/bazelisk) installed as `bazel`.

```sh
make toolchain      # once: fetch Anthropic's source at a pinned commit and bootstrap the compiler
make verify         # proofs, gate, example tests, comparison with Lean
make demo-failure   # watch the gate refuse the first attempt
make dev            # fast recheck of checkout/ after an edit
echo "10000 500 P40 A300" | bazel run //cli:pricing    # 4300 5700 500 6200
```

There are no official Rattle binaries, and the bootstrap takes hours.
The first `make verify` also checks Rattle's own logic and standard library.

### On a Mac with Apple silicon

This example was built and checked on an M4 Pro, in an arm64 Linux VM with 12 CPUs and 32 GiB.
The bootstrap took five hours and the first `make verify` 25 minutes.
After that, `make dev` takes about 12 seconds.

```sh
limactl create --name=rattle --vm-type=vz --rosetta --cpus=12 --memory=32 --disk=150 \
  --mount-only "$PWD:w" template:ubuntu-24.04
limactl start rattle
limactl shell rattle
```

Rosetta runs the parts without AVX, and QEMU runs the rest.
In the VM, install the tools above and `qemu-user-static`, and set this before each `make`:

```sh
export RUN_UNDER="qemu-x86_64-static -cpu max"
```

Ubuntu 24.04 matters: Rosetta on macOS 15 did not start under the newer kernel of Ubuntu 25.10.

## Continuous verification

CI only runs `spec-guard`.
It does not check the proofs, because a hosted runner has neither a Rattle compiler nor the memory to bootstrap one.
Until it does, run `make verify` before merging.

## What this does and does not guarantee

**Proven, for every possible input:** `gate::checkout` meets the three approved rules, returns, does not panic and does not overflow.
Rattle's verified backend carries contracts from its intermediate representation down to the executable.

**Proven, but only memory safe:** `cli/src/main.rt`, which parses and prints.
A parsing bug there would not be caught by a proof.

**Trusted, not checked:**

- The spec says what the business actually wants.
  A wrong spec is proven just as rigorously as a right one.
- Rattle's front end, the AnTT proof checker, the model of x86 and Linux, and the compiler binary itself.
  See [Rattle's threat model](https://github.com/anthropics/rattle/blob/main/rattle/docs/THREAT_MODEL.md).
- Stack and heap: a verified program can still abort by running out of either.

That trusted base is larger and much younger than Lean's.
The trade is a smaller gap between proof and production for a less mature checker.

## Layout

```text
approved/                human-owned   the types and the approved rules
gate/                    human-owned   the contract that shipped code has to meet
checkout/src/            agent-owned   the production implementation and its contracts
checkout/specs/          agent-owned   what each function computes, exactly
checkout/proofs/         agent-owned   the loop invariant and the default tactic
cli/                     agent-owned   a program that prices orders from its input
tests/                                 5,000 requests and the Lean model's answers
walkthrough/attempt_1/                 the rejected first attempt
```
