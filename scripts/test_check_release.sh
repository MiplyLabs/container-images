#!/usr/bin/env bash
# Tests the format mode of scripts/check_release.sh against sample release files.
set -euo pipefail

cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

digest=ghcr.io/miplylabs/runner@sha256:$(printf 'a%.0s' $(seq 1 64))
fails=0

case_() {
  local name=$1 want=$2 content=$3 rc=0
  printf '%b' "$content" >"$WORK/release"
  RELEASE_FILE="$WORK/release" scripts/check_release.sh format >/dev/null 2>&1 || rc=$?
  if { [ "$want" = pass ] && [ "$rc" -eq 0 ]; } || { [ "$want" = fail ] && [ "$rc" -ne 0 ]; }; then
    printf 'ok   %s\n' "$name"
  else
    printf 'FAIL %s (rc=%s)\n' "$name" "$rc"
    fails=$((fails + 1))
  fi
}

case_ "empty file is 'nothing released'" pass ''
case_ "comments only" pass '# a comment\n\n# another\n'
case_ "one digest" pass "# c\n$digest\n"
case_ "digest with surrounding spaces" pass "  $digest  \n"
case_ "a tag is refused" fail 'ghcr.io/miplylabs/runner:latest\n'
case_ "a sha tag is refused" fail 'ghcr.io/miplylabs/runner:5768260\n'
case_ "short digest" fail 'ghcr.io/miplylabs/runner@sha256:abc\n'
case_ "uppercase hex" fail "ghcr.io/miplylabs/runner@sha256:$(printf 'A%.0s' $(seq 1 64))\n"
case_ "another image" fail "ghcr.io/evil/runner@sha256:$(printf 'a%.0s' $(seq 1 64))\n"
case_ "two digests" fail "$digest\n$digest\n"
case_ "trailing text" fail "$digest extra\n"

if [ "$fails" -gt 0 ]; then
  printf '\n%d failed\n' "$fails"
  exit 1
fi
printf '\nall passed\n'
