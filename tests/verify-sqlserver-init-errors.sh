#!/usr/bin/env bash
# Verify that init-db.sh of the sqlserver image reports a failing statement of 0_init-databases.sql: it still runs the
# rest of the script, then logs an ERROR instead of "database created". A normal start and a restart log no ERROR.
#
# Usage: tests/verify-sqlserver-init-errors.sh <version folder>
#   e.g. tests/verify-sqlserver-init-errors.sh 2022
set -Eeuo pipefail

version="${1:?usage: $0 <sqlserver version folder>}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
image="bonita-db-test/sqlserver-init:${version}"
broken_image="bonita-db-test/sqlserver-init-broken:${version}"
container="bonita-db-test-sqlserver-init-${version}-$$"
init_timeout="${INIT_TIMEOUT:-300}"
build_dir="$(mktemp -d)"
created="[init-db] database created"
error="[init-db] ERROR: the database initialization failed"

failures=0
pass() { echo "  ok   $*"; }
fail() { echo "  FAIL $*"; failures=$((failures + 1)); }
# the containers run with the image default sa password (ENV MSSQL_SA_PASSWORD in the Dockerfile)
sa_password="DeLorean1985"

remove_container() { docker rm -f "$container" >/dev/null 2>&1 || true; }
cleanup() {
  remove_container
  rm -rf "$build_dir"
}
trap cleanup EXIT

# Number of lines of the container log that contain $1 (captured first: with pipefail, "docker logs | grep" can fail
# on SIGPIPE; -a: the SQL Server log contains binary bytes).
count_in_log() {
  local logs
  logs="$(docker logs "$container" 2>&1)"
  grep -a -c -F -- "$1" <<<"$logs" || true
}

# Wait until init-db.sh has finished $1 runs: each run ends with either "database created" or the ERROR line.
wait_init_runs() {
  local waited=0
  while [ "$waited" -lt "$init_timeout" ]; do
    [ $(($(count_in_log "$created") + $(count_in_log "$error"))) -ge "$1" ] && return 0
    sleep 5; waited=$((waited + 5))
  done
  docker logs "$container" 2>&1 | tail -20 >&2
  return 1
}

# Result of query $4 on database $3, as user $1 with password $2.
query() {
  docker exec -e SQLCMDPASSWORD="$2" "$container" /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U "$1" -d "$3" \
    -Q "set nocount on; $4" -h -1 -W 2>/dev/null | tr -d '\r' || true
}

echo "== build $image from sqlserver/$version"
docker build -q -t "$image" "$repo_root/sqlserver/$version" >/dev/null

echo "== normal start, then restart"
docker run -d --name "$container" "$image" >/dev/null
if wait_init_runs 1; then pass "initialization finished"; else fail "initialization finished"; fi
if [ "$(count_in_log "$error")" = 0 ] && [ "$(count_in_log "$created")" = 1 ]; then pass "no ERROR, database created"; else fail "no ERROR, database created"; fi
docker restart "$container" >/dev/null
if wait_init_runs 2; then pass "initialization finished again after the restart"; else fail "initialization finished again after the restart"; fi
if [ "$(count_in_log "$error")" = 0 ]; then pass "no ERROR on the restart (every block already done)"; else fail "no ERROR on the restart"; fi
remove_container

echo "== init script whose first statement fails"
cp -r "$repo_root/sqlserver/$version/." "$build_dir/"
{ printf 'SELECT * FROM dbo.bonita_init_test_missing_table\nGO\n'; cat "$repo_root/sqlserver/$version/0_init-databases.sql"; } \
  >"$build_dir/0_init-databases.sql"
docker build -q -t "$broken_image" "$build_dir" >/dev/null
docker run -d --name "$container" "$broken_image" >/dev/null
if wait_init_runs 1; then pass "initialization finished"; else fail "initialization finished"; fi
if [ "$(count_in_log "$error")" = 1 ]; then pass "ERROR logged"; else fail "ERROR logged"; fi
if [ "$(count_in_log "$created")" = 0 ]; then pass "no 'database created'"; else fail "no 'database created'"; fi
if [ "$(query bonita bpm bonita 'select 1')" = 1 ]; then
  pass "the statements after the failing one still ran (bonita logs in to its database)"
else
  fail "the statements after the failing one still ran (bonita logs in to its database)"
fi
xa_members="$(query sa "$sa_password" master "select count(*) from sys.database_role_members m
  join sys.database_principals r on r.principal_id = m.role_principal_id
  join sys.database_principals u on u.principal_id = m.member_principal_id
  where r.name = 'SqlJDBCXAUser' and u.name in ('bonita', 'business_data')")"
if [ "$xa_members" = 2 ]; then pass "the XA block at the end of the script still ran"; else fail "the XA block at the end of the script still ran ($xa_members members)"; fi

if [ "$failures" -gt 0 ]; then
  echo "== sqlserver/$version: $failures check(s) failed"
  exit 1
fi
echo "== sqlserver/$version: all checks passed"
