#!/usr/bin/env bash
# same_as_lean.sh PROGRAM REQUESTS ANSWERS
# RUN_UNDER may name an emulator, as for scripts/toolchain.sh.
set -euo pipefail

${RUN_UNDER:-} "$1" < "$2" | diff - "$3"
echo "$(wc -l < "$3") receipts are the same."
