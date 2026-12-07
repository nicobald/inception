COMPOSE = docker compose -f srcs/docker-compose.yml
DATA = /home/nbaldes/data

all: up

up: setup
	$(COMPOSE) up --build -d

setup:
	@mkdir -p $(DATA)/mariadb $(DATA)/wordpress
	@[ -f srcs/.env ] || cp srcs/.env.example srcs/.env
	@mkdir -p secrets
	@[ -f secrets/db_root_password.txt ] || openssl rand -hex 16 > secrets/db_root_password.txt
	@[ -f secrets/db_password.txt ] || openssl rand -hex 16 > secrets/db_password.txt
	@[ -f secrets/wp_admin_password.txt ] || openssl rand -hex 16 > secrets/wp_admin_password.txt
	@[ -f secrets/wp_user_password.txt ] || openssl rand -hex 16 > secrets/wp_user_password.txt

down:
	$(COMPOSE) down

logs:
	$(COMPOSE) logs -f

ps:
	$(COMPOSE) ps

fclean:
	$(COMPOSE) down -v --rmi all
	sudo rm -rf $(DATA)

re: fclean up

.PHONY: all up setup down logs ps fclean re
