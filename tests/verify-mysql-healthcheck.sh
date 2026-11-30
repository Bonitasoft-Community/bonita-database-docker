#!/usr/bin/env bash
# Verify that the mysql image healthcheck logs in as bonita: it must succeed while the bonita password is right, and
# fail once the password no longer matches (a "ping" healthcheck succeeds even when the login is refused).
#
# Usage: tests/verify-mysql-healthcheck.sh <version folder>
#   e.g. tests/verify-mysql-healthcheck.sh 8.0
set -Eeuo pipefail

version="${1:?usage: $0 <mysql version folder>}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
image="bonita-db-test/mysql:${version}"
container="bonita-db-test-mysql-hc-${version}-$$"
health_timeout="${HEALTH_TIMEOUT:-180}"

failures=0
pass() { echo "  ok   $*"; }
fail() { echo "  FAIL $*"; failures=$((failures + 1)); }
cleanup() { docker rm -f "$container" >/dev/null 2>&1 || true; }
trap cleanup EXIT

wait_healthy() {
  local status="" waited=0
  while [ "$waited" -lt "$health_timeout" ]; do
    status="$(docker inspect -f '{{.State.Health.Status}}' "$container" 2>/dev/null || echo missing)"
    [ "$status" = healthy ] && return 0
    [ "$status" = missing ] && break
    sleep 3; waited=$((waited + 3))
  done
  docker logs "$container" 2>&1 | tail -15 >&2
  return 1
}

run_healthcheck() {
  docker exec "$container" /opt/bonita/healthcheck.sh >/dev/null 2>&1
}

echo "== build $image from mysql/$version"
docker build -q -t "$image" "$repo_root/mysql/$version" >/dev/null

docker run -d --name "$container" -e MYSQL_ROOT_PASSWORD=Test-Root-Pw "$image" >/dev/null
if wait_healthy; then pass "container healthy"; else fail "container healthy"; fi
if run_healthcheck; then pass "healthcheck succeeds with the right bonita password"; else fail "healthcheck succeeds with the right bonita password"; fi

# root password through MYSQL_PWD: -p on the command line makes the client print a warning
if docker exec -e MYSQL_PWD=Test-Root-Pw "$container" mysql -uroot -e "ALTER USER bonita IDENTIFIED BY 'changed-elsewhere'"; then
  if run_healthcheck; then fail "healthcheck fails once the bonita login is refused"; else pass "healthcheck fails once the bonita login is refused"; fi
else
  fail "change the bonita password as root (the healthcheck could not be tested with a refused login)"
fi

if [ "$failures" -gt 0 ]; then
  echo "== mysql/$version: $failures check(s) failed"
  exit 1
fi
echo "== mysql/$version: all checks passed"
