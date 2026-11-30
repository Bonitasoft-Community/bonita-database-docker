#!/bin/bash
set -eo pipefail

# the password goes through the environment rather than -P, which would show it in the process list
export SQLCMDPASSWORD="${BONITA_DB_PASSWORD:-bpm}"

# -C is to force "TrustServerCertificate"
args=(
  -U bonita
  -d bonita
  -Q "set nocount on; select count(*) from sys.objects"
  -h -1
  -W
  -k
  -C
)

if select="$(/opt/mssql-tools18/bin/sqlcmd "${args[@]}")" && [ "$select" -gt 1 ]; then
  exit 0
fi
exit 1
