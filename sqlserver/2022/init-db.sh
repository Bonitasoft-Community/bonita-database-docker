#!/bin/bash

# Warn when the sa password is still the default set by "ENV MSSQL_SA_PASSWORD" in the Dockerfile.
if [ "$MSSQL_SA_PASSWORD" = "DeLorean1985" ]; then
  echo >&2 "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] WARNING: MSSQL_SA_PASSWORD is the image default 'DeLorean1985': set MSSQL_SA_PASSWORD and do not publish port 1433."
fi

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

# restore strict non 0 exit code
set -e
echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] creating database"
/opt/mssql-tools18/bin/sqlcmd -C -U sa -P "${MSSQL_SA_PASSWORD}" -d master -i 0_init-databases.sql
echo "$(date "+%Y-%m-%d %H:%M:%S.%2N") [init-db] database created"
