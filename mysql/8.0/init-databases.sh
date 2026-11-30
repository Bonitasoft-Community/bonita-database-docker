#!/bin/bash
# Create the Bonita users and databases. Passwords come from the environment; the historical fixed value 'bpm'
# is kept only as a fallback for existing compose files and is reported loudly.
# Not executable on purpose: the mysql image entrypoint sources it, which provides docker_process_sql and mysql_warn.

if [ -z "$BONITA_DB_PASSWORD" ] || [ -z "$BUSINESS_DATA_DB_PASSWORD" ]; then
  mysql_warn "BONITA_DB_PASSWORD and/or BUSINESS_DATA_DB_PASSWORD not set: falling back to the publicly documented password 'bpm'."
  mysql_warn "set both variables (and DB_PASS / BIZ_DB_PASS on the bonita container) and do not publish port 3306."
fi

# Escape a value for a MySQL string literal (backslash, newline and single quote), as later mysql images do.
bonita_sql_escape_string_literal() {
  local escaped=${1//\\/\\\\}
  escaped=${escaped//$'\n'/\\n}
  printf '%s' "${escaped//\'/\\\'}"
}

docker_process_sql <<-EOSQL
	CREATE USER bonita IDENTIFIED BY '$(bonita_sql_escape_string_literal "${BONITA_DB_PASSWORD:-bpm}")';
	CREATE USER business_data IDENTIFIED BY '$(bonita_sql_escape_string_literal "${BUSINESS_DATA_DB_PASSWORD:-bpm}")';

	CREATE DATABASE bonita DEFAULT CHARACTER SET UTF8MB4;
	CREATE DATABASE business_data DEFAULT CHARACTER SET UTF8MB4;

	GRANT ALL ON bonita.* to bonita;
	GRANT ALL ON business_data.* to business_data;

	-- From MySQL 8.0, need to grant special XA rights:
	GRANT XA_RECOVER_ADMIN ON *.* to bonita, business_data;

	FLUSH PRIVILEGES;
EOSQL
