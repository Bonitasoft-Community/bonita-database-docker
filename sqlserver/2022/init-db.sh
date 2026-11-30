#!/bin/bash

# -C is to force "TrustServerCertificate"
args=(
  -U sa
  -P "${MSSQL_SA_PASSWORD}"
  -d master
  -Q 'set nocount on; select 1'
  -h -1
  -W
  -C
)
checkLogin="?"
maxTries=30
currentTries=0
# temporary disable strict command return code checking
echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] waiting for sa connection to be UP "
set +e
while [ $currentTries -lt $maxTries ] && [ "$checkLogin" != "1" ]; do
  ((currentTries++))
  echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] checking sa connection (${currentTries} / ${maxTries}) "
  checkLogin=$(/opt/mssql-tools18/bin/sqlcmd "${args[@]}")
  echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] check login result: (${currentTries} / ${maxTries}) *${checkLogin}*"
  sleep 2
done
echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] check login result: (${currentTries} / ${maxTries}) *${checkLogin}*"
echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] sa connection is UP"

# Warn when sa still accepts the default set by "ENV MSSQL_SA_PASSWORD" in the Dockerfile: the login above just used it.
if [ "$checkLogin" = "1" ] && [ "$MSSQL_SA_PASSWORD" = "DeLorean1985" ]; then
  echo >&2 "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] WARNING: MSSQL_SA_PASSWORD is the image default 'DeLorean1985' and sa accepts it. Do not publish port 1433."
  echo >&2 "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] WARNING: setting MSSQL_SA_PASSWORD on a later start does not change it: run ALTER LOGIN sa WITH PASSWORD = '<pw>', then set MSSQL_SA_PASSWORD to the new value."
fi

# restore strict non 0 exit code
set -e

# Login passwords come from the environment; the historical fixed value 'bpm' is kept only as a fallback for existing
# compose files and is reported loudly.
if [ -z "$BONITA_DB_PASSWORD" ] || [ -z "$BUSINESS_DATA_DB_PASSWORD" ]; then
  echo >&2 "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] WARNING: BONITA_DB_PASSWORD and/or BUSINESS_DATA_DB_PASSWORD not set: falling back to the publicly documented password 'bpm'."
  echo >&2 "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] WARNING: set both variables (and DB_PASS / BIZ_DB_PASS on the bonita container) and do not publish port 1433."
fi
bonita_pw="${BONITA_DB_PASSWORD:-bpm}"
bdm_pw="${BUSINESS_DATA_DB_PASSWORD:-bpm}"

echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] creating database"
# Passwords are passed as sqlcmd scripting variables, with single quotes doubled for the T-SQL string literals.
# The whole script runs even when a statement fails, and the failure is reported at the end. sqlcmd -b would stop at
# the first error instead: each IF NOT EXISTS block of 0_init-databases.sql is guarded by its first object only, so the
# rest of a half-run block would then be skipped at every later start. For the same reason, a failure inside such a
# block is reported only on the start where it happens: later starts skip the block, so check the log of that start.
init_status=0
init_output="$(/opt/mssql-tools18/bin/sqlcmd -C -U sa -P "${MSSQL_SA_PASSWORD}" -d master -i 0_init-databases.sql \
  -v "BONITA_PW=${bonita_pw//\'/\'\'}" "BDM_PW=${bdm_pw//\'/\'\'}" 2>&1)" || init_status=$?
printf '%s\n' "$init_output"
# sqlcmd exits 0 when a statement fails: look for its error messages (severity 11 and above)
if [ "$init_status" -ne 0 ] || grep -q -E 'Msg [0-9]+, Level (1[1-9]|2[0-9]), ' <<<"$init_output"; then
  echo >&2 "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] ERROR: the database initialization failed: see the sqlcmd messages above"
  exit 1
fi
echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] database created"
