#!/bin/bash
# Warn when the root password is still the default set by "ENV MYSQL_ROOT_PASSWORD" in the Dockerfile.
# Not executable on purpose: the mysql image entrypoint sources it, during the first initialization only, and provides
# mysql_warn.
if [ "$MYSQL_ROOT_PASSWORD" = "root" ]; then
  mysql_warn "MYSQL_ROOT_PASSWORD is the image default 'root': the root accounts have just been created with it. Do not publish port 3306."
  mysql_warn "setting MYSQL_ROOT_PASSWORD on a later start does not change it: run ALTER USER ... IDENTIFIED BY '<pw>'; for each root account ('root'@'localhost' and 'root'@'%' by default), or start again on an empty data directory with MYSQL_ROOT_PASSWORD set."
fi
