#!/usr/bin/env bash
# Smoke-tests a built runner image: every tool runs at its pinned version, the runner is there,
# and sudo is blocked under the flags the runner host uses (--cap-drop ALL, no-new-privileges).
#
#   runner/test.sh <image>        e.g. runner/test.sh miply-runner:test
set -euo pipefail

image=${1:?usage: runner/test.sh <image>}
cd "$(dirname "$0")"

arg() { sed -n "s/^ARG $1=//p" Dockerfile; }

fails=0
pass() { printf 'ok   %s\n' "$1"; }
fail() {
  printf 'FAIL %s\n' "$1"
  fails=$((fails + 1))
}

in_image() {
  docker run --rm --cap-drop ALL --security-opt no-new-privileges --entrypoint bash "$image" -c "$1"
}

expect_version() {
  local name=$1 cmd=$2 want=$3 out
  if out=$(in_image "$cmd" 2>&1) && grep -qF -- "$want" <<<"$out"; then
    pass "$name $want"
  else
    fail "$name: want $want, got: $(head -1 <<<"$out")"
  fi
}

expect_version gitleaks 'gitleaks version' "$(arg GITLEAKS_VERSION)"
expect_version osv-scanner 'osv-scanner --version' "$(arg OSV_SCANNER_VERSION)"
expect_version trivy 'trivy --version' "$(arg TRIVY_VERSION)"
expect_version zizmor 'zizmor --version' "$(arg ZIZMOR_VERSION)"
expect_version semgrep 'semgrep --version' "$(arg SEMGREP_VERSION)"

for tool in gh jq gcc git curl unzip pkg-config; do
  if in_image "command -v $tool" >/dev/null 2>&1; then pass "$tool on PATH"; else fail "$tool on PATH"; fi
done

for bin in docker dockerd containerd runc docker-buildx; do
  if in_image "command -v $bin || test -e /usr/local/lib/docker/cli-plugins/$bin" >/dev/null 2>&1; then
    fail "no $bin (jobs have no Docker socket)"
  else
    pass "no $bin (jobs have no Docker socket)"
  fi
done

if in_image 'pkg-config --exists gtk+-3.0 xkbcommon wayland-client'; then
  pass "GTK, xkbcommon and wayland dev libraries (pedallion's eframe/rfd build)"
else
  fail "GTK, xkbcommon and wayland dev libraries (pedallion's eframe/rfd build)"
fi

# A throwaway Postgres inside the job, as the unprivileged runner user, over TCP with the password.
pg_out=$(in_image "start-postgres ciuser cipass cidb 5432 >/dev/null &&
  PGPASSWORD=cipass psql -h localhost -U ciuser -d cidb -tA -c 'select current_user' -c 'select current_database()' -c 'show server_encoding' -c 'show server_version_num'" 2>&1 || true)
pg_got=$(tail -4 <<<"$pg_out" | tr '\n' ' ')
pg_ver=$(tail -1 <<<"$pg_out")
if [ "$pg_got" = "ciuser cidb UTF8 $pg_ver " ] && [ "$((pg_ver / 10000))" = "$(arg POSTGRES_MAJOR)" ]; then
  pass "start-postgres runs PostgreSQL $(arg POSTGRES_MAJOR) (UTF8) as runner and accepts a password login"
else
  fail "start-postgres: $(tail -3 <<<"$pg_out" | tr '\n' ' ')"
fi
if in_image 'start-postgres ciuser cipass cidb 5432 >/dev/null && PGPASSWORD=wrong psql -h localhost -U ciuser -d cidb -c "select 1"' >/dev/null 2>&1; then
  fail "start-postgres refuses a wrong password"
else
  pass "start-postgres refuses a wrong password"
fi

# A job can pipx-install its own tools as runner, and they land on PATH.
if in_image 'pipx install --quiet diff-cover==10.6.0 >/dev/null 2>&1 && diff-cover --version' >/dev/null 2>&1; then
  pass "a job can pipx install a tool as runner and run it"
else
  fail "a job can pipx install a tool as runner and run it"
fi

# No private key may ship in this public image (PostgreSQL's ssl-cert dependency generates one).
if docker run --rm --user root --entrypoint bash "$image" -c \
  'test ! -e /etc/ssl/private/ssl-cert-snakeoil.key && test -z "$(find /etc/ssl/private -type f 2>/dev/null)"'; then
  pass "no private keys under /etc/ssl/private"
else
  fail "no private keys under /etc/ssl/private"
fi

if [ "$(in_image 'id -un')" = runner ]; then pass "runs as runner"; else fail "runs as runner"; fi
if in_image 'test -x /home/runner/run.sh'; then pass "run.sh present"; else fail "run.sh present"; fi
if in_image 'sudo -n true' >/dev/null 2>&1; then
  fail "sudo is blocked under no-new-privileges"
else
  pass "sudo is blocked under no-new-privileges"
fi

if [ "$fails" -gt 0 ]; then
  printf '\n%d failed\n' "$fails"
  exit 1
fi
printf '\nall passed\n'
