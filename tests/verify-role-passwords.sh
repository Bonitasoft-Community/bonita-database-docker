#!/usr/bin/env bash
# Verify that a database image creates the bonita and business_data users with the passwords from
# BONITA_DB_PASSWORD / BUSINESS_DATA_DB_PASSWORD, falls back to 'bpm' with a warning when they are not set,
# and still reports healthy in both cases.
#
# Usage: tests/verify-role-passwords.sh <vendor> <version folder>
#   e.g. tests/verify-role-passwords.sh postgres 16
#        tests/verify-role-passwords.sh mysql 8.0
#        tests/verify-role-passwords.sh sqlserver 2022
set -Eeuo pipefail

vendor="${1:?usage: $0 <postgres|mysql|sqlserver> <version folder>}"
version="${2:?usage: $0 <postgres|mysql|sqlserver> <version folder>}"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
image="bonita-db-test/${vendor}:${version}"
container="bonita-db-test-${vendor}-${version}-$$"
health_timeout="${HEALTH_TIMEOUT:-300}"
# single quote, space, backslash, dollar and double quote, to check the escaping of each init script
bonita_pw="Bo nita'pw\\\$x\"1"
bdm_pw="Bd m'pw\\\$y\"2"

failures=0
pass() { echo "  ok   $*"; }
fail() { echo "  FAIL $*"; failures=$((failures + 1)); }
cleanup() { docker rm -f "$container" >/dev/null 2>&1 || true; }
trap cleanup EXIT

# Try to log in as $1 with password $2 on database $3, over TCP to the container IP (never the local socket or
# loopback, which the postgres image trusts without a password; the mysql image has no hostname command to find the IP).
# Outputs are captured before they are compared: with pipefail, "cmd | grep -q" fails when grep exits early and cmd gets SIGPIPE.
can_login() {
  local user="$1" password="$2" db="$3" ip out=""
  ip="$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$container")"
  case "$vendor" in
    postgres)
      out="$(docker exec -e PGPASSWORD="$password" "$container" psql -h "$ip" -U "$user" -d "$db" -tAc "select 1" 2>/dev/null)" || true ;;
    mysql)
      out="$(docker exec -e MYSQL_PWD="$password" "$container" mysql -h"$ip" -u"$user" -D"$db" -N -e "select 1" 2>/dev/null)" || true ;;
    sqlserver)
      out="$(docker exec "$container" /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U "$user" -P "$password" -d "$db" -Q "set nocount on; select 1" -h -1 -W 2>/dev/null)" || true ;;
    *) echo "unknown vendor: $vendor" >&2; exit 2 ;;
  esac
  [ "$out" = 1 ]
}

wait_healthy() {
  local status="" waited=0
  while [ "$waited" -lt "$health_timeout" ]; do
    status="$(docker inspect -f '{{.State.Health.Status}}' "$container" 2>/dev/null || echo missing)"
    [ "$status" = healthy ] && return 0
    [ "$status" = missing ] && break
    sleep 5; waited=$((waited + 5))
  done
  echo "  container status after ${waited}s: ${status}" >&2
  docker logs "$container" 2>&1 | tail -20 >&2
  return 1
}

check_login() { # expect(ok|refused) user password db label
  if can_login "$2" "$3" "$4"; then
    [ "$1" = ok ] && pass "$5" || fail "$5"
  else
    [ "$1" = refused ] && pass "$5" || fail "$5"
  fi
}

warning_logged() {
  local logs
  logs="$(docker logs "$container" 2>&1)"
  # -a: the SQL Server log contains binary bytes
  grep -a -q "BONITA_DB_PASSWORD and/or BUSINESS_DATA_DB_PASSWORD not set" <<<"$logs"
}

echo "== build $image from $vendor/$version"
docker build -q -t "$image" "$repo_root/$vendor/$version" >/dev/null

echo "== scenario 1: passwords set"
docker run -d --name "$container" -e "BONITA_DB_PASSWORD=$bonita_pw" -e "BUSINESS_DATA_DB_PASSWORD=$bdm_pw" "$image" >/dev/null
if wait_healthy; then pass "container healthy (healthcheck uses the env password)"; else fail "container healthy"; fi
check_login ok      bonita        "$bonita_pw" bonita        "bonita logs in with BONITA_DB_PASSWORD"
check_login ok      business_data "$bdm_pw"    business_data "business_data logs in with BUSINESS_DATA_DB_PASSWORD"
check_login refused bonita        bpm          bonita        "bonita/bpm refused"
check_login refused business_data bpm          business_data "business_data/bpm refused"
if warning_logged; then fail "no fallback warning logged"; else pass "no fallback warning logged"; fi
cleanup

echo "== scenario 2: passwords not set (fallback)"
docker run -d --name "$container" "$image" >/dev/null
if wait_healthy; then pass "container healthy"; else fail "container healthy"; fi
check_login ok bonita        bpm bonita        "bonita/bpm accepted"
check_login ok business_data bpm business_data "business_data/bpm accepted"
if warning_logged; then pass "fallback warning logged"; else fail "fallback warning logged"; fi
cleanup

if [ "$failures" -gt 0 ]; then
  echo "== $vendor/$version: $failures check(s) failed"
  exit 1
fi
echo "== $vendor/$version: all checks passed"
