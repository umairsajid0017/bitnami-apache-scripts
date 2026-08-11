#!/bin/bash
set -euo pipefail

# Create a new SSL domain
PRIMARY_DOMAIN="${1:-}"

if [[ -z "$PRIMARY_DOMAIN" ]]; then
  echo "Usage: sudo $0 example.com [extra.example.com ...]"
  exit 1
fi

DOMAIN_DIR="/home/bitnami/$PRIMARY_DOMAIN"
CERTS_DIR="/opt/bitnami/apache/conf/certs/$PRIMARY_DOMAIN"
LE_DIR="/etc/letsencrypt/live/$PRIMARY_DOMAIN"

# Run certbot to obtain certificate
certbot certonly \
  --webroot \
  --webroot-path="$DOMAIN_DIR" \
  --cert-name "$PRIMARY_DOMAIN" \
  -d "$PRIMARY_DOMAIN" \
  --non-interactive \
  --agree-tos \
  -m "umair.sheikh@bannugul.me" \
  --keep-until-expiring

# Configure 10 days auto-renewal
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
"$SCRIPT_DIR/configure_auto_renew.sh" "$PRIMARY_DOMAIN"

# Create apache certs directory
mkdir -p "$CERTS_DIR"

# Copy certs
cp "$LE_DIR/fullchain.pem" "$CERTS_DIR/server.crt"
cp "$LE_DIR/privkey.pem" "$CERTS_DIR/server.key"

# Set permissions
chmod 644 "$CERTS_DIR/server.crt"
chmod 600 "$CERTS_DIR/server.key"

# Reload apache
/opt/bitnami/apache/bin/apachectl graceful

echo "✓ SSL created successfully for $PRIMARY_DOMAIN"
