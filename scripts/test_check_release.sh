#!/usr/bin/env bash
# Tests scripts/check_release.sh. Format cases run offline; with REMOTE=1 (CI's checks job, needs
# docker buildx and gh with a token) two negative remote cases run against GitHub's actions-runner image.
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

rc=0
RELEASE_FILE="$WORK/missing" scripts/check_release.sh format >/dev/null 2>&1 || rc=$?
if [ "$rc" -ne 0 ]; then printf 'ok   %s\n' "missing file fails"; else printf 'FAIL %s\n' "missing file fails"; fails=$((fails + 1)); fi

if [ "${REMOTE:-0}" = 1 ]; then
  ar=ghcr.io/actions/actions-runner
  remote_case() {
    local name=$1 ref=$2 rc=0
    printf '%s\n' "$ref" >"$WORK/release"
    RELEASE_IMAGE=$ar RELEASE_FILE="$WORK/release" scripts/check_release.sh remote >"$WORK/out" 2>&1 || rc=$?
    if [ "$rc" -ne 0 ] && grep -q "$3" "$WORK/out"; then printf 'ok   %s\n' "$name"; else
      printf 'FAIL %s (rc=%s): %s\n' "$name" "$rc" "$(tail -1 "$WORK/out")"; fails=$((fails + 1)); fi
  }
  # Multi-arch, but not built by our workflow: platforms pass, provenance must fail.
  remote_case "foreign multi-arch image fails provenance" \
    "$ar@sha256:6d0b2d80d80f143f77dcb676e50920100bbb547e39e883454d57f45ab8c31300" "platforms linux/amd64,linux/arm64"
  # One architecture's manifest alone: the platform check must fail.
  remote_case "single-arch digest fails platforms" \
    "$ar@sha256:4037925f16bd0626196684aff1853dabd242675c82efe08f0a2d376694738d19" "multi-arch index"
fi

if [ "$fails" -gt 0 ]; then
  printf '\n%d failed\n' "$fails"
  exit 1
fi
printf '\nall passed\n'
