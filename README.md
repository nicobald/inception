*This project has been created as part of the 42 curriculum by nbaldes.*

# Inception

## Description

Inception is a system administration project. The goal is to build a small
web infrastructure with Docker Compose, inside a virtual machine, without
using any ready-made image: every image is built from a Dockerfile written
for the project, on top of Debian.

The stack is made of three services, each one in its own container:

- **nginx**: the only entry point, on port 443, with TLSv1.2 / TLSv1.3 only.
- **wordpress**: WordPress with php-fpm (no web server inside).
- **mariadb**: the WordPress database.

```
browser --HTTPS 443--> nginx --FastCGI 9000--> wordpress --SQL 3306--> mariadb
                         |                        |                      |
                         +---- wordpress_data ----+                 mariadb_data
```

The website is available at `https://nbaldes.42.fr`.

## Instructions

Requirements: a Linux virtual machine with Docker, Docker Compose v2, `make`
and `openssl`.

1. Make the domain point to the local machine by adding this line to
   `/etc/hosts`:

   ```
   127.0.0.1 nbaldes.42.fr
   ```

2. Build and start everything:

   ```
   make
   ```

3. Open `https://nbaldes.42.fr` in a browser. The certificate is self-signed,
   so the browser shows a warning that has to be accepted.

| Command | Effect |
|---|---|
| `make` | Create the data folders, the `.env` file and the secrets if they are missing, build the images and start the containers |
| `make down` | Stop and remove the containers (data is kept) |
| `make ps` | Show the state of the containers |
| `make logs` | Follow the logs |
| `make fclean` | Remove containers, images, volumes and all the data |
| `make re` | `fclean` then `make` |

More details in [USER_DOC.md](USER_DOC.md) and [DEV_DOC.md](DEV_DOC.md).

## Project description

### Use of Docker and sources included

Everything needed to configure the project is in the `srcs` folder:

```
Makefile
secrets/                     created by make, ignored by git
srcs/
  docker-compose.yml
  .env                       created by make from .env.example, ignored by git
  .env.example
  requirements/
    mariadb/    Dockerfile, conf/50-server.cnf, tools/setup.sh
    nginx/      Dockerfile, conf/nginx.conf
    wordpress/  Dockerfile, conf/www.conf, tools/setup.sh
```

Each service has its own folder with a Dockerfile, a `conf` folder for its
configuration file and, when needed, a `tools` folder for its startup script.
The Makefile calls `docker-compose.yml`, which builds the three images from
these Dockerfiles and starts the containers.

### Main design choices

- **Base image**: `debian:bookworm`, the penultimate stable version of Debian.
- **One process per container, running as PID 1 in the foreground**:
  `nginx -g "daemon off;"`, `php-fpm8.2 -F` and `mariadbd`. The startup scripts
  end with `exec`, so the service replaces the shell and receives the stop
  signal directly. No `tail -f`, no infinite loop, no background process.
- **MariaDB setup without a temporary server**: on first start the script
  creates the database and the users with `mariadbd --bootstrap`, which reads
  SQL and exits. Nothing is started in the background.
- **WordPress installed with WP-CLI**: the script downloads WordPress, writes
  `wp-config.php`, installs the site and creates the two users, only if it is
  not already done. On the next starts it goes straight to php-fpm.
- **Start order**: wordpress waits until mariadb is healthy (healthcheck with
  `mariadb-admin ping`), nginx starts after wordpress.
- **Restart policy**: `restart: always`, so a container that crashes is
  started again.
- **TLS**: a self-signed certificate is generated when the nginx image is
  built. The private key is never in the Git repository.
- **Passwords**: stored in Docker secrets, never in the Dockerfiles, in the
  `.env` file or in Git.

### Virtual Machines vs Docker

A virtual machine emulates a whole computer: it has its own kernel and its own
operating system, on top of a hypervisor. It is heavy (several GB, starts in
tens of seconds) but fully isolated.

A Docker container shares the kernel of the host and only isolates processes,
with namespaces and cgroups. It contains just the program and its libraries,
so it is light (a few MB to a few hundred MB) and starts in about a second.
An image also guarantees that the service runs the same way everywhere.
The isolation is weaker than a VM, since the kernel is shared.

In this project both are used: the VM gives a clean machine where we are root,
and Docker runs each service in its own container inside it.

### Secrets vs Environment Variables

An environment variable is visible with `docker inspect`, in the process
environment and often in logs. It is fine for configuration that is not
confidential: domain name, database name, user names.

A Docker secret is a file mounted in the container at `/run/secrets/<name>`,
only in the services that ask for it. It does not appear in `docker inspect`
or in the image. Here the `.env` file holds the non-confidential variables and
the four passwords are secrets, read by the startup scripts with `cat`.

### Docker Network vs Host Network

With the host network, a container uses the network of the machine directly:
no isolation, every port it opens is open on the host, and containers cannot
be reached by name.

With a Docker bridge network, the containers are on a private network. They
reach each other by service name (`mariadb`, `wordpress`) thanks to Docker's
internal DNS, and only the ports that are published are reachable from
outside. Here only nginx publishes a port (443); ports 9000 and 3306 stay
inside the `inception` network.

### Docker Volumes vs Bind Mounts

A bind mount links a folder of the host directly to a folder of the container.
It depends on the host path and Docker does not manage it.

A named volume is created and managed by Docker (`docker volume ls`,
`docker volume inspect`), has a name, and can be shared between containers.
When it is empty, Docker fills it with the content of the image.

The project uses two named volumes, `mariadb_data` and `wordpress_data`.
They are configured with the `local` driver so that their data is stored in
`/home/nbaldes/data/mariadb` and `/home/nbaldes/data/wordpress` on the host,
as the subject requires. They are still named volumes, not bind mounts.

## Resources

- Docker documentation: https://docs.docker.com/
- Dockerfile best practices: https://docs.docker.com/build/building/best-practices/
- Compose file reference: https://docs.docker.com/reference/compose-file/
- Docker secrets in Compose: https://docs.docker.com/compose/how-tos/use-secrets/
- nginx documentation: https://nginx.org/en/docs/
- MariaDB documentation: https://mariadb.com/kb/en/documentation/
- PHP-FPM configuration: https://www.php.net/manual/en/install.fpm.configuration.php
- WP-CLI commands: https://developer.wordpress.org/cli/commands/
- WordPress requirements: https://wordpress.org/about/requirements/

### Use of AI

An AI assistant (Claude) was used for this project:

- to write a first version of the Dockerfiles, the startup scripts, the
  configuration files, `docker-compose.yml` and the Makefile;
- to test the stack (HTTPS access, TLS versions, persistence, restart after
  a crash, port change) and fix the problems found;
- to draft this README, `USER_DOC.md` and `DEV_DOC.md`.

The generated files were tested on the running stack and reviewed before
submission.
