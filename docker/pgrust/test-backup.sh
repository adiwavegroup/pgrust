#!/usr/bin/env bash
# Run against a disposable image, without exposing a port or mounting host data.
set -euo pipefail
id=$(docker run --rm -d --network none -e POSTGRES_PASSWORD=fixture "${1:?pass the image to test}")
trap 'docker rm -fv "$id" >/dev/null' EXIT
docker exec -i -e PGHOST=127.0.0.1 -e PGUSER=postgres -e PGPASSWORD=fixture "$id" bash -se <<'SQLTEST'
set -eu
for i in {1..60}; do pg_isready -q && break; sleep 1; done
psql -d postgres -v ON_ERROR_STOP=1 -c 'CREATE DATABASE restored'
psql -d postgres -v ON_ERROR_STOP=1 -c 'CREATE TABLE probe(id int PRIMARY KEY); INSERT INTO probe VALUES (42)'
pg_dumpall --globals-only >/tmp/globals.sql
pg_dump -Fc -f /tmp/test.dump postgres
pg_restore --list /tmp/test.dump >/dev/null
pg_restore --exit-on-error -d restored /tmp/test.dump
[[ $(psql -At -d restored -c 'SELECT id FROM probe') == 42 ]]
SQLTEST
