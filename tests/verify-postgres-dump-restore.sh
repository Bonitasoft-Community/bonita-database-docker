#!/usr/bin/env bash
# Verify that a postgres image restores plain-text dumps (bonita.dump and business_data.dump) found in /opt/bonita/dump
# when the database is first initialized.
#
# Usage: tests/verify-postgres-dump-restore.sh <version folder>
#   e.g. tests/verify-postgres-dump-restore.sh 16
set -Eeuo pipefail

version="${1:?usage: $0 <postgres version folder>}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
image="bonita-db-test/postgres:${version}"
container="bonita-db-test-restore-${version}-$$"
health_timeout="${HEALTH_TIMEOUT:-180}"
dump_dir="$(mktemp -d)"

failures=0
pass() { echo "  ok   $*"; }
fail() { echo "  FAIL $*"; failures=$((failures + 1)); }
cleanup() {
  docker rm -f "$container" >/dev/null 2>&1 || true
  rm -rf "$dump_dir"
}
trap cleanup EXIT

wait_healthy() {
  local status="" waited=0
  while [ "$waited" -lt "$health_timeout" ]; do
    if [ "$(docker inspect -f '{{.State.Running}}' "$container" 2>/dev/null || echo false)" != true ]; then
      echo "  container stopped" >&2
      break
    fi
    status="$(docker inspect -f '{{.State.Health.Status}}' "$container")"
    [ "$status" = healthy ] && return 0
    sleep 3; waited=$((waited + 3))
  done
  docker logs "$container" 2>&1 | tail -15 >&2
  return 1
}

# Value of "select x from restore_check" in database $1, read as its owner over the local socket.
restored_value() {
  docker exec "$container" psql -U "$1" -d "$1" -tAc "select x from restore_check" 2>/dev/null || true
}

echo "== build $image from postgres/$version"
docker build -q -t "$image" "$repo_root/postgres/$version" >/dev/null

# minimal plain-text SQL dumps: the format "pg_dump bonita > bonita.dump" writes, without its header and SET lines
printf 'CREATE TABLE restore_check (x int);\nINSERT INTO restore_check VALUES (42);\n' >"$dump_dir/bonita.dump"
printf 'CREATE TABLE restore_check (x int);\nINSERT INTO restore_check VALUES (43);\n' >"$dump_dir/business_data.dump"
chmod 755 "$dump_dir" && chmod 644 "$dump_dir"/*.dump

echo "== start with plain-text dumps in /opt/bonita/dump"
docker run -d --name "$container" -v "$dump_dir":/opt/bonita/dump:ro "$image" >/dev/null
if wait_healthy; then pass "container healthy after the restore"; else fail "container healthy after the restore"; fi
if [ "$(restored_value bonita)" = 42 ]; then pass "bonita.dump restored"; else fail "bonita.dump restored"; fi
if [ "$(restored_value business_data)" = 43 ]; then pass "business_data.dump restored"; else fail "business_data.dump restored"; fi

if [ "$failures" -gt 0 ]; then
  echo "== postgres/$version: $failures check(s) failed"
  exit 1
fi
echo "== postgres/$version: all checks passed"
