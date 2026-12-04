#!/bin/sh
set -eu

: "${DATABASE_URL:?DATABASE_URL is required}"
: "${WPRS_SECRET_SEED:?WPRS_SECRET_SEED is required}"

CONFIG_PATH="${WPRS_CONFIG:-/tmp/wprs.toml}"

toml_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

key() {
  printf '%s:%s' "$WPRS_SECRET_SEED" "$1" | sha256sum | cut -d' ' -f1
}

{
  echo "[database]"
  echo 'driver = "postgres"'
  printf 'url = "%s"\n' "$(toml_escape "$DATABASE_URL")"
  echo 'prefix = "wp_"'
  echo "pool_max = ${WPRS_DB_POOL_MAX:-16}"
  echo ""
  echo "[storage]"
  if [ -n "${S3_BUCKET:-}" ]; then
    path_style=true
    [ "${S3_FORCE_PATH_STYLE:-true}" = "false" ] && path_style=false
    echo 'driver = "s3"'
    printf 'endpoint = "%s"\n' "$(toml_escape "$S3_ENDPOINT")"
    printf 'region = "%s"\n' "$(toml_escape "${S3_REGION:-us-east-1}")"
    printf 'bucket = "%s"\n' "$(toml_escape "$S3_BUCKET")"
    printf 'access_key_id = "%s"\n' "$(toml_escape "$S3_ACCESS_KEY")"
    printf 'secret_access_key = "%s"\n' "$(toml_escape "$S3_SECRET_KEY")"
    echo "path_style = $path_style"
  else
    echo 'driver = "local"'
  fi
  echo ""
  echo "[cache]"
  echo "shared = true"
  echo "page_cache = true"
  echo ""
  echo "[server]"
  echo "compression = true"
  echo "bundle_admin_scripts = true"
  echo ""
  echo "[mail]"
  echo 'transport = "log"'
  echo 'log_path = "/tmp/wprs-mail.jsonl"'
  echo ""
  echo "[wordpress]"
  case "${WPRS_SITE_URL:-}" in https://*) echo "FORCE_SSL_ADMIN = true" ;; esac
  for name in AUTH_KEY SECURE_AUTH_KEY LOGGED_IN_KEY NONCE_KEY AUTH_SALT SECURE_AUTH_SALT LOGGED_IN_SALT NONCE_SALT; do
    printf '%s = "%s"\n' "$name" "$(key "$name")"
  done
} > "$CONFIG_PATH"
chmod 600 "$CONFIG_PATH"

export WPRS_CONFIG="$CONFIG_PATH"
exec /usr/local/bin/wprs-entrypoint.sh "$@"
