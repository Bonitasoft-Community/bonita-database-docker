#!/bin/bash
# Warn when the superuser password is still the default set by "ENV POSTGRES_PASSWORD" in the Dockerfile.
# Not executable on purpose: the postgres image entrypoint sources it, during the first initialization only, and has
# set POSTGRES_USER, the name of the superuser.
if [ "$POSTGRES_PASSWORD" = "change-me" ]; then
  echo >&2 "WARNING: POSTGRES_PASSWORD is the image default 'change-me': the superuser \"${POSTGRES_USER:-postgres}\" has just been created with it. Do not publish port 5432."
  echo >&2 "WARNING: setting POSTGRES_PASSWORD on a later start does not change it: run ALTER ROLE \"${POSTGRES_USER:-postgres}\" PASSWORD '<pw>'; or start again on an empty data directory with POSTGRES_PASSWORD set."
fi
