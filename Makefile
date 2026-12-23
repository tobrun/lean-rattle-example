.PHONY: toolchain verify dev demo-failure

BAZEL ?= bazel
# Under an emulator, the tests need it too. See scripts/toolchain.sh.
TEST_FLAGS := $(if $(RUN_UNDER),--test_env=RUN_UNDER --test_env=PATH=$(CURDIR)/scripts/emulated:/usr/bin:/bin)

# Fetch Rattle's source and bootstrap its compiler. This takes hours, once.
toolchain:
	scripts/toolchain.sh

# Everything: the proofs, the gate, the example tests and the comparison with Lean.
verify:
	$(BAZEL) build //...
	$(BAZEL) test $(TEST_FLAGS) //...

# Recheck the agent-owned crate after an edit. It is fast, but gives no verdict.
dev:
	$(BAZEL) run //checkout:checkout.dev

# Walkthrough: show the gate refusing the agent's first attempt.
demo-failure:
	$(BAZEL) build //walkthrough/attempt_1
	@log=$$(mktemp); \
	if $(BAZEL) build //walkthrough/attempt_1/gate:attempt_1_gate 2> "$$log"; then \
		echo "unexpected: the first attempt was accepted"; exit 1; \
	fi; \
	cat "$$log"; \
	grep -q "goal returns-clause-within_cap" "$$log" || { echo "unexpected: it failed for another reason"; exit 1; }; \
	echo; echo "The gate refused the first attempt, as expected."
