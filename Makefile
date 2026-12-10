# ==============================================
# INCEPTION PROJECT - MAKEFILE
# ==============================================

COMPOSE_FILE = ./srcs/docker-compose.yml
COMPOSE = docker compose -f "$(COMPOSE_FILE)"
export INCEPTION_DATA_DIR ?= $(or $(DATA_DIR),$(HOME)/data)
DATA_PATHS = "$$INCEPTION_DATA_DIR/mariadb" "$$INCEPTION_DATA_DIR/wordpress" "$$INCEPTION_DATA_DIR/portainer"
REMOVE_DATA = rm -rf -- $(DATA_PATHS) || sudo rm -rf -- $(DATA_PATHS)
SSL_DIR = ./srcs/ssl

.PHONY: all up cert down stop restart clean fclean destroy logs ps check-data-dir

all: up

up: check-data-dir cert
	@mkdir -p -- $(DATA_PATHS)
	@$(COMPOSE) up -d --build

cert:
	@set -e; \
		compose_env="$$( $(COMPOSE) config --environment )"; \
		domain="$$(printf '%s\n' "$$compose_env" | sed -n 's/^DOMAIN_NAME=//p')"; \
		bash ./srcs/requirements/nginx/tools/generate-certificate.sh "$$domain" "$(SSL_DIR)"

down:
	@$(COMPOSE) down

stop:
	@$(COMPOSE) stop

restart:
	@$(COMPOSE) restart

logs:
	@$(COMPOSE) logs -f

ps:
	@$(COMPOSE) ps

clean: check-data-dir
	@$(COMPOSE) down --volumes
	@$(REMOVE_DATA)

fclean: check-data-dir
	@$(COMPOSE) down --volumes --rmi local
	@$(REMOVE_DATA)

destroy: fclean

check-data-dir:
	@case "$$INCEPTION_DATA_DIR/" in \
		*/./*|*/../*) echo "Use an absolute INCEPTION_DATA_DIR path without . or .. segments." >&2; exit 1 ;; \
		/*[!/]*/) ;; \
		*) echo "Set INCEPTION_DATA_DIR to an absolute directory below / (default: ~/data)." >&2; exit 1 ;; \
	esac
