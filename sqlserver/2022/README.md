# Pre-configured Microsoft SQL Server database image to work with Bonita

This image is based on the [official Microsoft SQL Server image](https://hub.docker.com/_/microsoft-mssql-server).

## Additions

### Configuration

Default value for `MSSQL_PID` environment variable is `Express`, but you can change it by
setting `-e 'MSSQL_PID=Enterprise'`, for instance, when creating a container.

See more configuration on [Microsoft Official base image](https://hub.docker.com/_/microsoft-mssql-server).

Check the list of available tags [on Microsoft site](https://mcr.microsoft.com/v2/mssql/server/tags/list)
to update to the latest version.

### Databases

This image is configured with the two databases required by Bonita:

* `bonita` (connection user `bonita`, password from `BONITA_DB_PASSWORD`)
* `business_data` (connection user `business_data`, password from `BUSINESS_DATA_DB_PASSWORD`)

Set both variables (and the matching `DB_PASS` / `BIZ_DB_PASS` on the Bonita container). If they are not set, the image falls
back to the historical password `bpm` and logs a warning; in that case never publish port 1433 outside the Docker network.

The passwords are applied only when the database is first initialized (empty data directory): setting the variables
later does not change them, and the healthcheck then fails. To change the passwords of an existing database, run as the
administrator (`/opt/mssql-tools18/bin/sqlcmd -C -U sa`):

```sql
ALTER LOGIN bonita WITH PASSWORD = '<pw>';
ALTER LOGIN business_data WITH PASSWORD = '<pw>';
```

then set both variables to the new values.

## How to use this image

The simple way:

```shell
docker run -d --name bonita-sqlserver -e 'MSSQL_SA_PASSWORD=<sa-password>' -e BONITA_DB_PASSWORD=<pw> -e BUSINESS_DATA_DB_PASSWORD=<pw> -p 127.0.0.1:1433:1433 bonitasoft/bonita-sqlserver:2022-CU28
```

The more-complete way:

```shell
docker run -d \
      --name bonita-sqlserver \
      -e 'MSSQL_SA_PASSWORD=Change-Me-123' \
      -e 'BONITA_DB_PASSWORD=<pw>' \
      -e 'BUSINESS_DATA_DB_PASSWORD=<pw>' \
      -e 'MSSQL_RPC_PORT=135' \
      -e 'MSSQL_DTC_TCP_PORT=51000' \
      -p 127.0.0.1:1433:1433 \
      -p 127.0.0.1:135:135 \
      -p 127.0.0.1:51000:51000 \
      bonitasoft/bonita-sqlserver:2022-CU28
```

## Container shell access

```shell
docker exec -it bonita-sqlserver bash
```

## Viewing SQL Server logs

```shell
docker logs bonita-sqlserver
```

## How to use this image with Bonita

Please refer to [Bonitasoft official documentation](https://documentation.bonitasoft.com/bonita/latest/runtime/bonita-docker-installation)
for examples on how to run this image using a Bonita Docker image.
