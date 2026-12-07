# Developer documentation

## Set up the environment from scratch

### Prerequisites

- A Linux virtual machine whose user is `nbaldes` (the data goes to
  `/home/nbaldes/data`).
- Docker Engine with the Compose v2 plugin (`docker compose version`).
- `make` and `openssl`.
- The user must be allowed to run `docker` (member of the `docker` group) and
  `sudo` (used by `make fclean` to delete the data).

### Domain name

Add this line to `/etc/hosts` of the virtual machine:

```
127.0.0.1 nbaldes.42.fr
```

### Configuration files

| File | Content | In Git |
|---|---|---|
| `srcs/.env.example` | Template of the environment variables | yes |
| `srcs/.env` | Copy of the template, created by `make` if missing | no |
| `secrets/*.txt` | One password per file, created by `make` if missing | no |

Variables of `srcs/.env`:

| Variable | Use |
|---|---|
| `DOMAIN_NAME` | URL of the WordPress site |
| `MYSQL_DATABASE` | Name of the database |
| `MYSQL_USER` | Database user used by WordPress |
| `WP_TITLE` | Title of the site |
| `WP_ADMIN_USER`, `WP_ADMIN_EMAIL` | WordPress administrator (the name must not contain "admin") |
| `WP_USER`, `WP_USER_EMAIL` | Second WordPress user (role author) |

Secrets, mounted in the containers at `/run/secrets/<name>`:

| File | Used by |
|---|---|
| `secrets/db_root_password.txt` | mariadb |
| `secrets/db_password.txt` | mariadb, wordpress |
| `secrets/wp_admin_password.txt` | wordpress |
| `secrets/wp_user_password.txt` | wordpress |

`make` generates random passwords with `openssl rand -hex 16`. To use your own,
create the files before the first `make`.

## Build and launch

```
make
```

This runs the `setup` rule, then `docker compose -f srcs/docker-compose.yml up --build -d`.

`setup` does three things, only when they are missing:

1. creates `/home/nbaldes/data/mariadb` and `/home/nbaldes/data/wordpress`;
2. copies `srcs/.env.example` to `srcs/.env`;
3. creates the four files of `secrets/`.

Makefile rules:

| Rule | Command run |
|---|---|
| `make` / `make up` | `setup`, then `docker compose up --build -d` |
| `make down` | `docker compose down` |
| `make ps` | `docker compose ps` |
| `make logs` | `docker compose logs -f` |
| `make fclean` | `docker compose down -v --rmi all`, then `sudo rm -rf /home/nbaldes/data` |
| `make re` | `fclean` then `up` |

## What happens at startup

1. **mariadb** starts. On the first start, `tools/setup.sh` creates the
   database, the user `MYSQL_USER` and sets the root password with
   `mariadbd --bootstrap`. Then it runs `exec mariadbd`.
2. When the healthcheck of mariadb succeeds, **wordpress** starts.
   `tools/setup.sh` downloads WordPress, creates `wp-config.php`, installs the
   site and creates the two users with WP-CLI, each step only if it is not
   already done. Then it runs `exec php-fpm8.2 -F`.
3. **nginx** starts and forwards `.php` requests to `wordpress:9000`.

## Manage the containers and volumes

All `docker compose` commands need `-f srcs/docker-compose.yml`.

| Need | Command |
|---|---|
| State of the containers | `docker compose -f srcs/docker-compose.yml ps` |
| Logs of one service | `docker logs nginx` (or `wordpress`, `mariadb`) |
| Shell in a container | `docker exec -it wordpress bash` |
| Rebuild one service after a change | `docker compose -f srcs/docker-compose.yml up --build -d nginx` |
| Restart one service | `docker compose -f srcs/docker-compose.yml restart nginx` |
| List images | `docker images` |
| List volumes | `docker volume ls` |
| Where a volume stores its data | `docker volume inspect inception_mariadb_data` |
| List networks | `docker network ls` |
| Containers on the network | `docker network inspect inception_inception` |

Connect to the database:

```
docker exec -it mariadb mariadb -u root -p
```

The password is in `secrets/db_root_password.txt`. Then for example:

```
SHOW DATABASES;
USE wordpress;
SHOW TABLES;
SELECT user_login FROM wp_users;
```

List the WordPress users with WP-CLI:

```
docker exec wordpress wp user list --allow-root
```

Check the TLS versions accepted by nginx:

```
openssl s_client -connect nbaldes.42.fr:443 -tls1_2
openssl s_client -connect nbaldes.42.fr:443 -tls1_1
```

The first one shows the certificate, the second one fails.

### Changing a port

- **Port published on the host**: in `srcs/docker-compose.yml`, service
  `nginx`, change the left side of `"443:443"`.
- **Port nginx listens on in the container**: change `listen 443 ssl;` in
  `srcs/requirements/nginx/conf/nginx.conf` and the right side of `"443:443"`.
- **php-fpm port**: change `listen = 9000` in
  `srcs/requirements/wordpress/conf/www.conf` and `fastcgi_pass wordpress:9000;`
  in the nginx configuration.
- **MariaDB port**: change `port = 3306` in
  `srcs/requirements/mariadb/conf/50-server.cnf`. The address used by WordPress
  is written in `wp-config.php` on the first start (`--dbhost=mariadb:3306` in
  `srcs/requirements/wordpress/tools/setup.sh`), so also update `DB_HOST` in
  `/home/nbaldes/data/wordpress/wp-config.php`.

Then run `make` again: the images are rebuilt and the containers recreated.

## Where the data is stored and how it persists

| Volume | Mounted in | Data on the host |
|---|---|---|
| `inception_mariadb_data` | mariadb: `/var/lib/mysql` | `/home/nbaldes/data/mariadb` |
| `inception_wordpress_data` | wordpress and nginx: `/var/www/html` | `/home/nbaldes/data/wordpress` |

They are Docker named volumes that use the `local` driver with the options
`type: none`, `o: bind` and `device: <path>`, so Docker manages them but their
content is in `/home/nbaldes/data`.

- `make down`, a reboot of the virtual machine or a rebuild of the images do
  not touch the data: the startup scripts see that the database and the site
  already exist and skip the installation.
- Only `make fclean` deletes the data.
- The containers use `restart: always`: after a crash or a reboot they are
  started again by Docker.
