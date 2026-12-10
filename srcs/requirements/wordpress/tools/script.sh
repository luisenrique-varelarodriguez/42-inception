#!/bin/bash
set -e

# Read secrets from Docker secrets files
if [ -f /run/secrets/mysql_user ]; then
  MYSQL_USER=$(cat /run/secrets/mysql_user)
fi

if [ -f /run/secrets/mysql_user_password ]; then
  MYSQL_USER_PASSWORD=$(cat /run/secrets/mysql_user_password)
fi

if [ -f /run/secrets/wp_admin_user ]; then
  WP_ADMIN_USER=$(cat /run/secrets/wp_admin_user)
fi

if [ -f /run/secrets/wp_admin_pass ]; then
  WP_ADMIN_PASS=$(cat /run/secrets/wp_admin_pass)
fi

if [ -f /run/secrets/wordpress_user ]; then
  WORDPRESS_USER=$(cat /run/secrets/wordpress_user)
fi

if [ -f /run/secrets/wordpress_user_password ]; then
  WORDPRESS_USER_PASSWORD=$(cat /run/secrets/wordpress_user_password)
fi

if [ -z "$MYSQL_DATABASE" ] || [ -z "$MYSQL_USER" ] || \
   [ -z "$MYSQL_USER_PASSWORD" ] || [ -z "$DB_HOST" ] || \
   [ -z "$DOMAIN_NAME" ] || [ -z "$WP_ADMIN_USER" ] || \
   [ -z "$WP_ADMIN_PASS" ]; then
    echo "Error: Missing required environment variables or secrets"
    exit 1
fi

WP_DIR="/var/www/html"
MARKER="$WP_DIR/.initialized"
wp_cli=(wp --allow-root --skip-plugins --skip-themes)

mkdir -p "$WP_DIR" /run/php
cd "$WP_DIR"

if [ ! -f wp-config.php ]; then
    if [ -f "$MARKER" ]; then
        echo "Error: wp-config.php is missing from the initialized WordPress volume" >&2
        exit 1
    fi

    # Fill in missing core files without replacing files left by an earlier start.
    cp -an /usr/src/wordpress/. .
    "${wp_cli[@]}" config create \
        --dbname="$MYSQL_DATABASE" \
        --dbuser="$MYSQL_USER" \
        --dbpass="$MYSQL_USER_PASSWORD" \
        --dbhost="$DB_HOST" \
        --skip-check
fi

echo "Waiting for MariaDB to accept WordPress connections..."
for attempt in {1..20}; do
    if "${wp_cli[@]}" db query 'SELECT 1' --connect-timeout=3 >/dev/null 2>&1; then
        break
    fi
    if [ "$attempt" -eq 20 ]; then
        echo "Error: MariaDB is unavailable to WordPress" >&2
        exit 1
    fi
    sleep 3
done

enable_redis_cache() {
    if ! "${wp_cli[@]}" plugin is-installed redis-cache; then
        "${wp_cli[@]}" plugin install redis-cache || return
    fi
    "${wp_cli[@]}" config set WP_REDIS_HOST redis && \
    "${wp_cli[@]}" config set WP_REDIS_PORT 6379 --raw && \
    "${wp_cli[@]}" plugin activate redis-cache && \
    wp redis enable --allow-root
}

if [ -f "$MARKER" ]; then
    if ! "${wp_cli[@]}" core is-installed; then
        echo "Error: WordPress could not find its installation in the configured database" >&2
        exit 1
    fi
else
    "${wp_cli[@]}" core install \
        --url="https://$DOMAIN_NAME" \
        --title="${PROJECT:-Inception}" \
        --admin_user="$WP_ADMIN_USER" \
        --admin_password="$WP_ADMIN_PASS" \
        --admin_email="${LOGIN:-admin}@inception.com" \
        --skip-email

    if [ -n "$WORDPRESS_USER" ] && [ -n "$WORDPRESS_USER_EMAIL" ] && [ -n "$WORDPRESS_USER_PASSWORD" ] && \
        ! "${wp_cli[@]}" user get "$WORDPRESS_USER" --field=ID >/dev/null 2>&1; then
        "${wp_cli[@]}" user create "$WORDPRESS_USER" "$WORDPRESS_USER_EMAIL" \
            --user_pass="$WORDPRESS_USER_PASSWORD" \
            --role=author
    fi

    if php -r 'exit(@fsockopen("redis", 6379, $error, $message, 2) === false ? 1 : 0);' && \
        ! enable_redis_cache; then
        echo "Warning: Redis object cache setup failed" >&2
    fi

    touch "$MARKER"
fi

chown -R www-data:www-data "$WP_DIR"

exec /usr/sbin/php-fpm8.2 -F
