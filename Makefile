# ==============================================
# INCEPTION PROJECT - MAKEFILE
# ==============================================

COMPOSE_FILE = ./srcs/docker-compose.yml
COMPOSE = docker compose -f "$(COMPOSE_FILE)"
DATA_DIR = $(HOME)/data
SSL_DIR = ./srcs/ssl

.PHONY: all up cert down stop restart clean fclean destroy logs ps

all: up

up: cert
	@mkdir -p $(DATA_DIR)/mariadb $(DATA_DIR)/wordpress $(DATA_DIR)/portainer
	@$(COMPOSE) up -d --build

cert:
	@set -e; \
		compose_env="$$( $(COMPOSE) config --environment )"; \
		domain="$$(printf '%s\n' "$$compose_env" | sed -n 's/^DOMAIN_NAME=//p')"; \
		bash ./srcs/requirements/nginx/tools/generate-certificate.sh "$$domain" "$(SSL_DIR)"

down:
	@docker compose -f $(COMPOSE_FILE) down

stop:
	@docker compose -f $(COMPOSE_FILE) stop

restart:
	@docker compose -f $(COMPOSE_FILE) restart

logs:
	@docker compose -f $(COMPOSE_FILE) logs -f

ps:
	@docker compose -f $(COMPOSE_FILE) ps

clean: down
	@rm -rf $(DATA_DIR)/mariadb/* $(DATA_DIR)/wordpress/* $(DATA_DIR)/portainer/*

fclean: down
	@docker compose -f $(COMPOSE_FILE) down -v --rmi all
	@rm -rf $(DATA_DIR)
	@echo "✅ Cleaned: containers, images and data"

destroy:
	@echo "⚠️  Removing ALL Docker resources..."
	-@docker stop $$(docker ps -qa) 2>/dev/null || true
	-@docker rm $$(docker ps -qa) 2>/dev/null || true
	-@docker rmi -f $$(docker images -qa) 2>/dev/null || true
	-@docker volume rm $$(docker volume ls -q) 2>/dev/null || true
	-@docker network rm $$(docker network ls -q) 2>/dev/null || true
	@rm -rf $(DATA_DIR)
	@echo "✅ All Docker resources have been removed."
