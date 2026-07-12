#!/bin/bash
set -euo pipefail

# Renew a Let's Encrypt SSL certificate for a Bitnami Apache virtual host.
#
# Usage:
#   sudo ./renew_ssl_domain.sh example.com [extra.example.com ...]
#
# Notes:
#   - The first domain is treated as the primary and is used as the certbot
#     lineage name (--cert-name) so the SAME certificate is renewed in place
#     instead of certbot silently creating a "<domain>-0001" duplicate when the
#     requested domain set differs from the existing one.
#   - Pass every domain that should be on the cert. Any domain listed here MUST
#     resolve to this server, otherwise the ACME webroot challenge will 404.

PRIMARY_DOMAIN="${1:-}"

if [[ -z "$PRIMARY_DOMAIN" ]]; then
  echo "Usage: sudo $0 example.com [extra.example.com ...]"
  exit 1
fi

DOMAIN_DIR="/home/bitnami/$PRIMARY_DOMAIN"
CERTS_DIR="/opt/bitnami/apache/conf/certs/$PRIMARY_DOMAIN"
LE_DIR="/etc/letsencrypt/live/$PRIMARY_DOMAIN"

if [[ ! -d "$DOMAIN_DIR" ]]; then
  echo "ERROR: webroot '$DOMAIN_DIR' does not exist." >&2
  exit 1
fi

# Build the -d flags from all provided domains.
DOMAIN_ARGS=()
for d in "$@"; do
  DOMAIN_ARGS+=(-d "$d")
done

echo "Renewing SSL for: $*"

certbot certonly \
  --webroot \
  --webroot-path="$DOMAIN_DIR" \
  --cert-name "$PRIMARY_DOMAIN" \
  "${DOMAIN_ARGS[@]}" \
  --non-interactive \
  --keep-until-expiring

if [[ ! -f "$LE_DIR/fullchain.pem" || ! -f "$LE_DIR/privkey.pem" ]]; then
  echo "ERROR: expected cert files not found in '$LE_DIR'." >&2
  exit 1
fi

mkdir -p "$CERTS_DIR"

cp "$LE_DIR/fullchain.pem" "$CERTS_DIR/server.crt"
cp "$LE_DIR/privkey.pem" "$CERTS_DIR/server.key"

chmod 644 "$CERTS_DIR/server.crt"
chmod 600 "$CERTS_DIR/server.key"

# Correct reload method for Bitnami
/opt/bitnami/apache/bin/apachectl graceful

echo "✓ SSL updated successfully for $PRIMARY_DOMAIN"

# Verify what is actually being served now.
echo "Served certificate validity:"
echo | openssl s_client -servername "$PRIMARY_DOMAIN" -connect "$PRIMARY_DOMAIN:443" 2>/dev/null \
  | openssl x509 -noout -dates
