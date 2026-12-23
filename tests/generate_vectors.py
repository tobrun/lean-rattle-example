#!/usr/bin/env python3
"""Writes requests for the checkout, with a fixed seed.

`tests/lean_answers.txt` has the answers of the Lean example's verified model:

    tests/generate_vectors.py > tests/requests.txt
    path/to/lean-verification-example/.lake/build/bin/oracle < tests/requests.txt > tests/lean_answers.txt
"""

import random

U32 = 2**32 - 1
I32 = 2**31
COUNT = 5_000


def amount(rng: random.Random) -> int:
    most = rng.choice([0, 1, 2, 999, 10_000, 1_000_000, U32])
    return rng.choice([most, rng.randint(0, most)])


def coupon(rng: random.Random) -> str:
    if rng.random() < 0.5:
        # Mostly everyday coupons, and some hostile ones.
        value = rng.choice([rng.randint(1, 60), rng.randint(-200, 900), rng.randint(-I32, I32 - 1)])
        return f"P{value}"
    value = rng.choice([rng.randint(1, 5_000), rng.randint(-5_000, 50_000), -I32, I32 - 1])
    return f"A{value}"


def main() -> None:
    rng = random.Random(20261223)
    for _ in range(COUNT):
        coupons = [coupon(rng) for _ in range(rng.choice([0, 1, 1, 2, 2, 3, 8]))]
        print(" ".join([str(amount(rng)), str(amount(rng)), *coupons]))


if __name__ == "__main__":
    main()
