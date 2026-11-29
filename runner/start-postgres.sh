#!/usr/bin/env bash
# start-postgres USER PASSWORD DB [PORT]: starts a throwaway PostgreSQL inside a CI job, as the
# job's own unprivileged user. Data lives in $RUNNER_TEMP (or /tmp), it listens on localhost only,
# and it needs no Docker. For jobs that would otherwise use a `services: postgres` container.
set -euo pipefail

usage="usage: start-postgres USER PASSWORD DB [PORT]"
user=${1:?$usage}
pass=${2:?$usage}
db=${3:?$usage}
port=${4:-5432}
bin=/usr/lib/postgresql/${POSTGRES_MAJOR:-17}/bin

data=$(mktemp -d "${RUNNER_TEMP:-/tmp}/pgdata.XXXXXX")
pwfile=$(mktemp)
printf '%s' "$pass" >"$pwfile"
# UTF8, like the postgres image's `services:` container it replaces (the default here would be SQL_ASCII).
"$bin/initdb" -D "$data" -U "$user" --pwfile="$pwfile" -A scram-sha-256 --encoding=UTF8 --locale=C.UTF-8 >/dev/null
rm -f "$pwfile"

"$bin/pg_ctl" -D "$data" -l "$data/server.log" -w \
  -o "-c listen_addresses=localhost -p $port -k $data" start >/dev/null

PGPASSWORD="$pass" "$bin/createdb" -h localhost -p "$port" -U "$user" "$db"
echo "postgres ready on localhost:$port (db $db, user $user, data $data)"
