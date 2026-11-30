#!/bin/bash
# Create the Bonita roles and databases. Passwords come from the environment; the historical fixed value 'bpm'
# is kept only as a fallback for existing compose files and is reported loudly.
set -eo pipefail

if [ -z "$BONITA_DB_PASSWORD" ] || [ -z "$BUSINESS_DATA_DB_PASSWORD" ]; then
  echo >&2 "WARNING: BONITA_DB_PASSWORD and/or BUSINESS_DATA_DB_PASSWORD not set: falling back to the publicly documented password 'bpm'."
  echo >&2 "WARNING: set both variables (and DB_PASS / BIZ_DB_PASS on the bonita container) and do not publish port 5432."
fi

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "${POSTGRES_DB:-$POSTGRES_USER}" \
  -v bonita_pw="${BONITA_DB_PASSWORD:-bpm}" -v bdm_pw="${BUSINESS_DATA_DB_PASSWORD:-bpm}" <<-'EOSQL'
	CREATE ROLE bonita LOGIN PASSWORD :'bonita_pw';

	CREATE DATABASE bonita
	  WITH OWNER = bonita
	       ENCODING = 'UTF8'
	       TABLESPACE = pg_default
	       CONNECTION LIMIT = -1;

	GRANT CONNECT, TEMPORARY ON DATABASE bonita TO public;

	GRANT ALL ON DATABASE bonita TO bonita;

	CREATE ROLE business_data LOGIN PASSWORD :'bdm_pw';

	CREATE DATABASE business_data
	  WITH OWNER = business_data
	       ENCODING = 'UTF8'
	       TABLESPACE = pg_default
	       CONNECTION LIMIT = -1;

	GRANT CONNECT, TEMPORARY ON DATABASE business_data TO public;

	GRANT ALL ON DATABASE business_data TO business_data;
EOSQL
