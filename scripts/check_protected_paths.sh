#!/usr/bin/env bash
# Fails when a change touches the human-owned parts of the verification
# pipeline: the approved spec, the gate, or the pipeline itself.
#
# Usage: scripts/check_protected_paths.sh <base-ref>
set -euo pipefail

base="${1:?usage: check_protected_paths.sh <base-ref>}"

protected=(
  "approved/"
  "gate/"
  "MODULE.bazel"
  ".bazelrc"
  ".bazelversion"
  ".github/"
  "scripts/"
)

touched="$(git diff --name-only "${base}...HEAD" -- "${protected[@]}")"

if [[ -n "${touched}" ]]; then
  echo "This change modifies human-owned verification files:"
  echo "${touched}" | sed 's/^/  - /'
  echo
  echo "The approved rules and the gate that enforces them can only change"
  echo "with human review. A maintainer must apply the 'spec-change-approved' label."
  exit 1
fi

echo "No human-owned verification files were modified."
