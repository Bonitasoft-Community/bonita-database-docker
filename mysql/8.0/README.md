# Pre-configured MySQL database image to work with Bonita

This image is based on the [official MySQL image](https://hub.docker.com/_/mysql).

## Additions

### Configuration

See [docker.cnf](https://github.com/Bonitasoft-Community/bonita-database-docker/blob/main/mysql/8.0/docker.cnf) config
file (located in `/etc/mysql/conf.d/` directory within the image itself).

### Databases

This image is configured with the two databases required by Bonita:

* `bonita` (connection user `bonita`, password from `BONITA_DB_PASSWORD`)
* `business_data` (connection user `business_data`, password from `BUSINESS_DATA_DB_PASSWORD`)

Set both variables (and the matching `DB_PASS` / `BIZ_DB_PASS` on the Bonita container). If they are not set, the image falls
back to the historical password `bpm` and logs a warning; in that case never publish port 3306 outside the Docker network.

The passwords are applied only when the database is first initialized (empty data directory): setting the variables
later does not change them, and the healthcheck then fails. To change the passwords of an existing database, run as the
administrator (`mysql -uroot -p`):

```sql
ALTER USER bonita IDENTIFIED BY '<pw>';
ALTER USER business_data IDENTIFIED BY '<pw>';
```

then set both variables to the new values.

## How to use the image

- Default way:

```shell
docker run -d --name bonita-mysql -e MYSQL_ROOT_PASSWORD=<root-password> -e BONITA_DB_PASSWORD=<pw> -e BUSINESS_DATA_DB_PASSWORD=<pw> -p 127.0.0.1:3306:3306 bonitasoft/bonita-mysql:8.0.46
```

- Using local volume for backup/restore:

```shell
docker run -d \
      --name bonita-mysql \
      -p 127.0.0.1:3306:3306 \
      -v /my/sql/folder:/opt/bonita/sql \
      bonitasoft/bonita-mysql:8.0.46
```

## Upgrading from an earlier 8.0.x image

On its first start on a data directory created by an earlier `bonitasoft/bonita-mysql:8.0.x` image, MySQL upgrades it in
place. This cannot be undone: the earlier image then refuses to start on that data directory ("Upgrading the server
from server version ... is not supported"). Back up the data directory, or dump the databases with the earlier image
still running, before switching tags:

```shell
docker exec bonita-mysql sh -c 'exec mysqldump --all-databases -uroot -p"$MYSQL_ROOT_PASSWORD"' > all-databases.sql
```

## Container shell access

```shell
docker exec -it bonita-mysql bash
```

## Viewing MySQL logs

```shell
docker logs bonita-mysql
```

## How to use this image with Bonita

Please refer to [Bonitasoft official documentation](https://documentation.bonitasoft.com/bonita/latest/runtime/bonita-docker-installation)
for examples on how to run this image using a Bonita Docker image.
