FROM debian:bookworm-slim

# Install PHP and necessary extensions
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        php-fpm \
        php-mysql \
        php-redis \
        php-zip \
        curl \
        default-mysql-client \
        ca-certificates && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Prepare the tools and core files for first-time setup.
RUN curl --fail --silent --show-error --location --retry 3 \
        -o /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar && \
    chmod +x /usr/local/bin/wp && \
    WP_CLI_CACHE_DIR=/tmp/wp-cli-cache wp core download --path=/usr/src/wordpress --allow-root && \
    rm -rf /tmp/wp-cli-cache

# Copy scripts
COPY ./tools/script.sh /script.sh

# Prepare the entrypoint and PHP-FPM pool.
RUN chmod +x /script.sh && \
    mkdir -p /var/www/html /run/php && \
    chown -R www-data:www-data /var/www/html && \
    sed -i 's/^listen = .*/listen = 9000/' /etc/php/8.2/fpm/pool.d/www.conf

EXPOSE 9000

ENTRYPOINT [ "/bin/bash", "/script.sh" ]
