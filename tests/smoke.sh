#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

find srcs/requirements -name '*.sh' -print0 | xargs -0 -n 1 bash -n
unset DOMAIN_NAME MYSQL_DATABASE DB_HOST LOGIN PROJECT WORDPRESS_USER_EMAIL

scratch=$(mktemp -d /tmp/inception-smoke.XXXXXX)
scratch=$(cd "$scratch" && pwd -P)
project=$(basename "$scratch" | tr '[:upper:]' '[:lower:]' | tr . -)
export INCEPTION_DATA_DIR="$scratch/data"
domain=inception-smoke.42.fr
origin="https://$domain"
upload_path=/wp-content/uploads/smoke-test.txt
upload_content='Inception smoke-test upload'
post_title='Inception smoke-test post'
services=(mariadb wordpress nginx)
compose=(docker compose --project-directory "$scratch" -p "$project" --env-file "$scratch/.env"
    -f srcs/docker-compose.yml -f "$scratch/compose.yml")
printf -v compose_command '%q ' "${compose[@]}"

cleanup() {
    local status=$?
    if [ -f "$scratch/compose.yml" ]; then
        if [ "$status" -ne 0 ]; then
            "${compose[@]}" ps -a >&2 || true
            "${compose[@]}" logs --no-color --tail 30 "${services[@]}" >&2 || true
        fi
        if ! make fclean "COMPOSE=$compose_command"; then
            echo "Cleanup failed. The test files are still in $scratch." >&2
            exit 1
        fi
    fi
    rm -rf -- "$scratch" || status=1
    exit "$status"
}
trap cleanup EXIT

mkdir -p "$INCEPTION_DATA_DIR/mariadb" "$INCEPTION_DATA_DIR/wordpress/wp-content/uploads"
printf '%s\n' "$upload_content" > "$INCEPTION_DATA_DIR/wordpress$upload_path"
ln -s "$PWD/srcs/requirements" "$scratch/requirements"
sed "s/^DOMAIN_NAME=.*/DOMAIN_NAME=$domain/" srcs/.env.example > "$scratch/.env"

(
    umask 077
    mkdir "$scratch/.secrets"
    printf '%s\n' wordpress_user > "$scratch/.secrets/mysql_user.txt"
    printf '%s\n' site-owner > "$scratch/.secrets/wp_admin_user.txt"
    printf '%s\n' site-author > "$scratch/.secrets/wordpress_user.txt"
    for secret in mysql_root_password mysql_user_password wp_admin_pass wordpress_user_password; do
        openssl rand -hex 24 > "$scratch/.secrets/$secret.txt"
    done
)

cat > "$scratch/compose.yml" <<'YAML'
services:
  mariadb:
    container_name: !reset null
    platform: linux/amd64
  wordpress:
    container_name: !reset null
    platform: linux/amd64
  nginx:
    container_name: !reset null
    platform: linux/amd64
    ports: !override
      - target: 443
        host_ip: 127.0.0.1
networks:
  inception:
    name: !reset null
YAML

wp() {
    "${compose[@]}" exec -T wordpress wp --allow-root --path=/var/www/html "$@" </dev/null
}

https() {
    local endpoint port
    endpoint=$("${compose[@]}" port nginx 443)
    port=${endpoint##*:}
    curl --fail --silent --show-error --noproxy '*' --max-time 25 \
        --cacert "$scratch/ssl/sscert.crt" \
        --connect-to "$domain:443:127.0.0.1:$port" \
        --connect-to "www.$domain:443:127.0.0.1:$port" "$@"
}

login() {
    local username=$1 secret=$2 cookies="$scratch/$1.cookies"
    https -c "$cookies" "$origin/wp-login.php" >/dev/null
    printf '%s' "$(cat "$scratch/.secrets/$secret.txt")" | https -b "$cookies" -c "$cookies" \
        --data-urlencode "log=$username" --data-urlencode 'pwd@-' --data 'testcookie=1' \
        --data-urlencode "redirect_to=$origin/wp-admin/" "$origin/wp-login.php" >/dev/null
    grep -q 'wordpress_logged_in_' "$cookies"
}

file_checksums() {
    "${compose[@]}" exec -T wordpress sha256sum /var/www/html/wp-config.php \
        /var/www/html/wp-includes/version.php "/var/www/html$upload_path" </dev/null
}

database_waits() {
    "${compose[@]}" logs --no-color wordpress | \
        awk '/Waiting for MariaDB to accept WordPress connections/ { count++ } END { print count+0 }'
}

"${compose[@]}" config --quiet
make cert "COMPOSE=$compose_command" "SSL_DIR=$scratch/ssl"
"${compose[@]}" build --pull --no-cache "${services[@]}"
"${compose[@]}" up -d --wait --wait-timeout 180 --no-build nginx

https "$origin/" > "$scratch/index.html"
grep -Fq 'Inception Project' "$scratch/index.html"
test "$(https "https://www.$domain$upload_path")" = "$upload_content"
users=$(wp user list --fields=user_login,roles --format=csv)
grep -Fxq 'site-owner,administrator' <<< "$users"
grep -Fxq 'site-author,author' <<< "$users"
login site-owner wp_admin_pass
login site-author wordpress_user_password
echo 'Passed: verified HTTPS and both WordPress logins.'

post_id=$(wp post create --post_title="$post_title" --post_status=publish --porcelain)
original_checksums=$(file_checksums)
original_waits=$(database_waits)
"${compose[@]}" stop mariadb
"${compose[@]}" restart --no-deps wordpress
for attempt in {1..20}; do
    if [ "$(database_waits)" -gt "$original_waits" ]; then
        break
    fi
    sleep 1
done
test "$(database_waits)" -gt "$original_waits"
"${compose[@]}" exec -T wordpress bash -c '! ( : </dev/tcp/127.0.0.1/9000 ) 2>/dev/null' </dev/null
test "$(file_checksums)" = "$original_checksums"
echo 'Passed: WordPress waited for MariaDB and preserved its files.'

"${compose[@]}" start mariadb
"${compose[@]}" up -d --wait --wait-timeout 120 --no-build --no-recreate nginx
test "$(https "$origin$upload_path")" = "$upload_content"
echo 'Passed: WordPress recovered when MariaDB returned.'

"${compose[@]}" up -d --wait --wait-timeout 150 --no-build --force-recreate "${services[@]}"
test "$(file_checksums)" = "$original_checksums"
test "$(wp post get "$post_id" --field=post_title)" = "$post_title"
test "$(wp user list --fields=user_login,roles --format=csv)" = "$users"
test "$(https "$origin$upload_path")" = "$upload_content"
echo 'Passed: the post, both accounts, and files persisted across container recreation.'
