#!/bin/bash
# Warn when the superuser password is still the default set by "ENV POSTGRES_PASSWORD" in the Dockerfile.
# Not executable on purpose: the postgres image entrypoint sources it.
if [ "$POSTGRES_PASSWORD" = "change-me" ]; then
  echo >&2 "WARNING: POSTGRES_PASSWORD is the image default 'change-me': set POSTGRES_PASSWORD and do not publish port 5432."
fi
