# Pre-configured Postgres database image to work with Bonita

This image is based on the [official Postgres image](https://hub.docker.com/_/postgres).

## Additions

### Configuration

The property `max_prepared_transactions` is required by Bonita and is set to `100`.

### Databases

This image is configured with the two databases required by Bonita:

* `bonita` (connection user `bonita`, password from `BONITA_DB_PASSWORD`)
* `business_data` (connection user `business_data`, password from `BUSINESS_DATA_DB_PASSWORD`)

Set both variables (and the matching `DB_PASS` / `BIZ_DB_PASS` on the Bonita container). If they are not set, the image falls
back to the historical password `bpm` and logs a warning; in that case never publish port 5432 outside the Docker network.

The passwords are applied only when the database is first initialized (empty data directory): setting the variables
later does not change them, and the healthcheck then fails. To change the passwords of an existing database, run as the
administrator (`psql -U postgres`):

```sql
ALTER ROLE bonita PASSWORD '<pw>';
ALTER ROLE business_data PASSWORD '<pw>';
```

then set both variables to the new values.

## How to use this image

- Default way:

```shell
docker run -d --name bonita-postgres -e POSTGRES_PASSWORD=<su-password> -e BONITA_DB_PASSWORD=<pw> -e BUSINESS_DATA_DB_PASSWORD=<pw> -p 127.0.0.1:5432:5432 bonitasoft/bonita-postgres:15.20
```

- Recommended way, to have datafiles out of container by binding a volume to **/var/lib/postgresql/data**:

```shell
docker run -d \
      --name bonita-postgres \
      -p 127.0.0.1:5432:5432 \
      -v /my/postgres/datadir:/var/lib/postgresql/data \
      bonitasoft/bonita-postgres:15.20
```

- With local volume for backup/restore and script exchange:

```shell
docker run -d \
      --name bonita-postgres \
      -p 127.0.0.1:5432:5432 \
      -v /my/postgres/datadir:/var/lib/postgresql/data \
      -v /my/sql/folder:/opt/bonita/sql \
      bonitasoft/bonita-postgres:15.20
```

## Upgrading from an earlier 15.x image

A data directory created by an earlier `bonitasoft/bonita-postgres:15.x` image starts with this one, without a dump and
restore: minor versions keep the data directory format. The "Migration to Version 15.x" sections of the
[PostgreSQL release notes](https://www.postgresql.org/docs/release/) list the one-off steps of each minor version.

One of them applies to data directories created before 15.7, such as those of the `15.3` and `15.4` images: the views
`pg_stats_ext` and `pg_stats_ext_exprs` keep showing statistics to roles that do not own the table. In the `bonita` and
`business_data` databases, whose tables all belong to their own user, this only matters if you gave other roles access.
To restrict the views, run as superuser the script shipped in the image, in each database:

```shell
for db in bonita business_data postgres template1; do
  docker exec bonita-postgres psql -U postgres -d "$db" -f /usr/local/share/postgresql/fix-CVE-2024-4317.sql
done
```

`template0` does not accept connections: the PostgreSQL 15.7 release notes explain how to run the script there too.

## Container shell access

```shell
docker exec -it bonita-postgres bash
```

## Viewing Postgres logs

```shell
docker logs bonita-postgres
```

## How to restore dump

It will restore dumps present in the volume `/opt/bonita/dump`

For plain text sql form, dumps must be named `bonita.dump` and `business_data.dump`

Create those dump using:

```shell
pg_dump -h localhost -p 5432 -Ubonita bonita > /opt/bonita/dump/bonita.dump
pg_dump -h localhost -p 5432 -Ubusiness_data business_data > /opt/bonita/dump/business_data.dump
```

For compressed format, dumps must be named `bonita.pgdump` and `business_data.pgdump`. This format is used with a .list
file that allow to whitelist items to restore:

```shell
# --quote-all-identifiers : ensure no issues with bonita columns name that use a PostgreSQL reserved word
# --encoding=utf8 : required
# -F c : use PostgreSQL compress format
pg_dump -h localhost -p 5432 -U bonita --quote-all-identifiers --encoding=utf8 -F c bonita > /opt/bonita/dump/bonita.pgdump

# prepare white-list file for pg_restore
# this will read backup file and generate a TOC (Table Of Content) stored in a white list file
# then edit this file to comment with a `;` items you don't want to restore 
pg_restore -l /opt/bonita/dump/bonita.pgdump > /opt/bonita/dump/bonita.list 

# same for BDM
pg_dump -h localhost -p 5432 -U business_data --quote-all-identifiers --encoding=utf8 -F c business_data > /opt/bonita/dump/business_data.pgdump
pg_restore -l /opt/bonita/dump/business_data.pgdump > /opt/bonita/dump/business_data.list 
```

Then run the docker using volume `-v /my/postgres/dump:/opt/bonita/dump`

    Note: if container already exists, it must be removed, using `docker rm <CONTAINER_ID>`, unless restore will not be applied

### Restore dump from file not using default 'bonita' schema

* Create a container with:
    * Extra parameter `-e POSTGRES_PASSWORD=mysecretpassword`, in order to be able to access the tables with a known
      user (`postgres`) and password
    * Extra volume mapping parameter with the dump file, to access it easily from within the container. For example:
      ```shell
      docker run -d --name postgres-from-dump -p 127.0.0.1:5432:5432 -e POSTGRES_PASSWORD=mysecretpassword -v /my/postgres/dump:/opt/bonita/dump bonitasoft/bonita-postgres:15.20
      ```
* Access the new container through `docker exec -it postgres-from-dump`
* Run `psql -U postgres bonita < ./my_dump_file.sql`

## How to use this image with Bonita

Please refer to [Bonitasoft official documentation](https://documentation.bonitasoft.com/bonita/latest/runtime/bonita-docker-installation)
for examples on how to run this image using a Bonita Docker image.
