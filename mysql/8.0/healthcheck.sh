#!/bin/bash
# source: https://github.com/docker-library/healthcheck
set -eo pipefail

# the image has no hostname command to find the container address
host="127.0.0.1"
user="bonita"
export MYSQL_PWD="${BONITA_DB_PASSWORD:-bpm}"

args=(
  # TCP rather than the local "mysqld.sock": the temporary server of the initialization only listens on the socket
  --protocol=tcp
  -h"$host"
  -u"$user"
  --silent
)

# run a query rather than "mysqladmin ping", which succeeds even when the login is refused
if select="$(echo 'SELECT 1' | mysql "${args[@]}")" && [ "$select" = '1' ]; then
  exit 0
fi

exit 1
