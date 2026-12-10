#!/bin/bash
set -eo pipefail

domain=$1
cert_dir=$2
cert="$cert_dir/sscert.crt"
key="$cert_dir/sskey.key"

case "$domain" in
    ""|*[!a-zA-Z0-9.-]*)
        echo "Set DOMAIN_NAME to a DNS hostname in srcs/.env." >&2
        exit 1
        ;;
esac

certificate_is_usable() {
    local names cert_public_key key_public_key

    [ -f "$cert" ] && [ -f "$key" ] || return 1
    openssl x509 -in "$cert" -noout -checkend 0 >/dev/null 2>&1 || return 1
    names=$(openssl x509 -in "$cert" -noout -ext subjectAltName 2>/dev/null | \
        tr ',' '\n' | sed 's/^[[:space:]]*//') || return 1
    grep -Fxiq "DNS:$domain" <<< "$names" || return 1
    grep -Fxiq "DNS:www.$domain" <<< "$names" || return 1

    cert_public_key=$(openssl x509 -in "$cert" -noout -pubkey 2>/dev/null) || return 1
    key_public_key=$(openssl pkey -in "$key" -passin pass: -pubout 2>/dev/null) || return 1
    [ "$cert_public_key" = "$key_public_key" ]
}

if certificate_is_usable; then
    exit 0
fi

mkdir -p "$cert_dir"
temporary_dir=$(mktemp -d "$cert_dir/.tmp.XXXXXXXX")
trap 'rm -f "$temporary_dir/sskey.key" "$temporary_dir/sscert.crt"; rmdir "$temporary_dir"' EXIT

echo "Generating self-signed certificate for $domain..."
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
    -keyout "$temporary_dir/sskey.key" \
    -out "$temporary_dir/sscert.crt" \
    -subj "/CN=$domain" \
    -addext "subjectAltName=DNS:$domain,DNS:www.$domain"
mv "$temporary_dir/sskey.key" "$key"
mv "$temporary_dir/sscert.crt" "$cert"
