#!/bin/bash
# Warn when the root password is still the default set by "ENV MYSQL_ROOT_PASSWORD" in the Dockerfile.
# Not executable on purpose: the mysql image entrypoint sources it, which provides mysql_warn.
if [ "$MYSQL_ROOT_PASSWORD" = "root" ]; then
  mysql_warn "MYSQL_ROOT_PASSWORD is the image default 'root': set MYSQL_ROOT_PASSWORD and do not publish port 3306."
fi
