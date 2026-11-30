# Database docker images ready to use with Bonita

## Supported DB vendors

* MySQL
    * [MySQL 8.0](mysql/8.0/README.md)
* PostgreSQL
    * [Postgres 9.6](postgres/9.6/README.md)
    * [Postgres 11](postgres/11/README.md)
    * [Postgres 12](postgres/12/README.md)
    * [Postgres 15](postgres/15/README.md)
    * [Postgres 16](postgres/16/README.md)
* Microsoft SQL Server (under the [MIT license](https://github.com/microsoft/mssql-docker/blob/master/LICENSE))
    * [SQL Server 2017](sqlserver/2017/README.md)
    * [SQL Server 2019](sqlserver/2019/README.md)
    * [SQL Server 2022](sqlserver/2022/README.md)
* Oracle
    * Not available publicly, as there is a redistribution License limitation

## Pre-configured databases

* bonita (user bonita, password from `BONITA_DB_PASSWORD`)
* business_data (user business_data, password from `BUSINESS_DATA_DB_PASSWORD`)

In the PostgreSQL 15 and 16, MySQL 8.0 and SQL Server 2022 images, both passwords fall back to `bpm`, with a warning in the
container log, when the variables are not set. The older images always use `bpm`. Never publish the database port outside
the Docker network with the fallback password: bind it to the loopback interface (`-p 127.0.0.1:<port>:<port>`) if the host
needs it.

The variables are read only when the database is first initialized (empty data directory). To change the passwords of an
existing database, see the README of each image.

## Build images locally

Run Docker command depending on the DB vendor and related version:

```shell
docker build -t bonitasoft/bonita-<vendor>:<version> .
```

For instance with PostgreSQL: `docker build -t bonitasoft/bonita-postgres:16.16 .`

## Publish images on Docker Hub

Use the publication Github action:

* Select the database vendor
* Set the vendor version folder
* Set an image version
* Set if this version should be tagged as latest 
