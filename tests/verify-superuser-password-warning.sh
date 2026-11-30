#!/usr/bin/env bash
# Verify that a database image warns when its superuser password is the default baked into the image, and stays quiet
# when the password is set.
#
# Usage: tests/verify-superuser-password-warning.sh <vendor> <version folder>
#   e.g. tests/verify-superuser-password-warning.sh postgres 16
#        tests/verify-superuser-password-warning.sh mysql 8.0
#        tests/verify-superuser-password-warning.sh sqlserver 2022
set -Eeuo pipefail

vendor="${1:?usage: $0 <postgres|mysql|sqlserver> <version folder>}"
version="${2:?usage: $0 <postgres|mysql|sqlserver> <version folder>}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
image="bonita-db-test/${vendor}:${version}"
container="bonita-db-test-su-${vendor}-${version}-$$"
health_timeout="${HEALTH_TIMEOUT:-300}"

case "$vendor" in
  postgres) password_var=POSTGRES_PASSWORD ;;
  mysql) password_var=MYSQL_ROOT_PASSWORD ;;
  sqlserver) password_var=MSSQL_SA_PASSWORD ;;
  *) echo "unknown vendor: $vendor" >&2; exit 2 ;;
esac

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
    sleep 5; waited=$((waited + 5))
  done
  docker logs "$container" 2>&1 | tail -15 >&2
  return 1
}

# Whether the container log contains $1.
logged() {
  local logs
  # captured first: with pipefail, "docker logs | grep -q" fails when grep exits early and docker logs gets SIGPIPE
  logs="$(docker logs "$container" 2>&1)"
  # -a: the SQL Server log contains binary bytes
  grep -a -q -- "$1" <<<"$logs"
}

warning_logged() { logged "$password_var is the image default"; }

echo "== build $image from $vendor/$version"
docker build -q -t "$image" "$repo_root/$vendor/$version" >/dev/null

echo "== superuser password not set"
docker run -d --name "$container" "$image" >/dev/null
if wait_healthy; then pass "container healthy"; else fail "container healthy"; fi
if warning_logged; then pass "default password warning logged"; else fail "default password warning logged"; fi
if logged "setting $password_var on a later start does not change it"; then pass "how to change it on an existing database logged"; else fail "how to change it on an existing database logged"; fi
cleanup

echo "== superuser password set"
# meets the SQL Server password policy
docker run -d --name "$container" -e "$password_var=Test-Superuser-Pw-1" "$image" >/dev/null
if wait_healthy; then pass "container healthy"; else fail "container healthy"; fi
if warning_logged; then fail "no default password warning"; else pass "no default password warning"; fi
cleanup

if [ "$failures" -gt 0 ]; then
  echo "== $vendor/$version: $failures check(s) failed"
  exit 1
fi
echo "== $vendor/$version: all checks passed"
