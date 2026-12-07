# User documentation

## What the stack provides

- A **WordPress website**, available at `https://nbaldes.42.fr`.
- A **WordPress administration panel**, at `https://nbaldes.42.fr/wp-admin`.
- A **MariaDB database** that stores the content of the website. It is not
  reachable from outside.

Everything goes through **nginx**, on port 443 (HTTPS) only. There is no HTTP
access on port 80.

## Start and stop the project

From the root of the repository:

| Action | Command |
|---|---|
| Start (builds the images the first time) | `make` |
| Stop, keeping the data | `make down` |
| Start again | `make` |
| Delete everything, including the website data | `make fclean` |

The first start takes a few minutes: the images are built and WordPress is
downloaded and installed.

## Access the website and the administration panel

The machine must know the domain name. Check that `/etc/hosts` contains:

```
127.0.0.1 nbaldes.42.fr
```

Then open `https://nbaldes.42.fr`. The certificate is self-signed: the browser
shows a warning, choose "Advanced" then "Accept the risk and continue".

To log in, open `https://nbaldes.42.fr/wp-admin` and use one of the two
accounts below.

## Credentials

The user names are in `srcs/.env`. The passwords are in the `secrets` folder,
one file per password. These files are created by `make` on the first run and
are never sent to Git.

| Account | User name | Password file |
|---|---|---|
| WordPress administrator | `WP_ADMIN_USER` in `srcs/.env` (`nbaldes`) | `secrets/wp_admin_password.txt` |
| WordPress user (author) | `WP_USER` in `srcs/.env` (`guest`) | `secrets/wp_user_password.txt` |
| Database user | `MYSQL_USER` in `srcs/.env` (`wp_user`) | `secrets/db_password.txt` |
| Database root | `root` | `secrets/db_root_password.txt` |

To read a password:

```
cat secrets/wp_admin_password.txt
```

To choose your own passwords, write them in these files **before the first
`make`**. Changing a file afterwards does not change the password already
stored in the database: change a WordPress password from the administration
panel (Users > Profile), or run `make fclean` then `make` to start again from
scratch (this deletes the website).

## Check that the services are running

```
make ps
```

The three containers `nginx`, `wordpress` and `mariadb` must be `Up`, and
`mariadb` must be `(healthy)`.

Other checks:

| Check | Command | Expected |
|---|---|---|
| Website answers in HTTPS | `curl -k -I https://nbaldes.42.fr` | `HTTP/1.1 200 OK` |
| No HTTP access | `curl -I http://nbaldes.42.fr` | connection refused |
| Logs of all services | `make logs` | no error repeated in a loop |
| Logs of one service | `docker logs wordpress` | ends after "WordPress installed" on first start |

If a container stops because of an error, Docker starts it again
automatically.
