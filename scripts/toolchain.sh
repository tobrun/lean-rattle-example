#!/usr/bin/env bash
# Puts the Rattle toolchain into .rattle: Anthropic's source at a pinned commit, and the compiler
# that its own bootstrap builds from that source. Rattle has no official binaries.
#
# The bootstrap takes hours and 32 GiB of memory. It needs Linux, rustup, gcc and git. The compiler
# uses AVX2, so on a processor or an emulator without it, set RUN_UNDER to a command that has it,
# such as RUN_UNDER="qemu-x86_64-static -cpu max".
set -euo pipefail

commit=3237c1496bb7566637d2bacf51c67d8c984d4e56
cd "$(dirname "$0")/.."

if [[ ! -d .rattle/.git ]]; then
  git init --quiet .rattle
  git -C .rattle remote add origin https://github.com/anthropics/rattle
fi
if [[ "$(git -C .rattle rev-parse --verify --quiet HEAD || true)" != "$commit" ]]; then
  git -C .rattle fetch --quiet --depth 1 origin "$commit"
  git -C .rattle checkout --quiet --detach FETCH_HEAD
fi

if [[ -x .rattle/rattle/build/rattle ]]; then
  echo "The compiler is already built: .rattle/rattle/build/rattle"
  exit
fi
(cd .rattle/antt && rustup target add x86_64-unknown-linux-musl)
.rattle/rattle/bootstrap.sh

# Bazel's rules run build/rattle itself, so under an emulator that has to be a script.
if [[ -n "${RUN_UNDER:-}" ]]; then
  compiler="$PWD/.rattle/rattle/build/rattle"
  mv "$compiler" "$compiler.x86_64"
  printf '#!/bin/sh\nexec %s "%s" "$@"\n' "$RUN_UNDER" "$compiler.x86_64" > "$compiler"
  chmod +x "$compiler"
fi
