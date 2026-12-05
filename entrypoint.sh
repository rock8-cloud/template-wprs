#!/bin/sh
set -eu

: "${DATABASE_URL:?DATABASE_URL is required}"
: "${WPRS_SECRET_SEED:?WPRS_SECRET_SEED is required}"

CONFIG_PATH="${WPRS_CONFIG:-/tmp/wprs.toml}"

# The managed database keeps extension views in "public", and the WPRS installer
# only runs on a schema without tables, so WPRS gets a schema of its own.
attempt=0
until psql "$DATABASE_URL" -qAtc 'CREATE SCHEMA IF NOT EXISTS wprs' >/dev/null; do
  attempt=$((attempt + 1))
  [ "$attempt" -ge 30 ] && { echo "rock8: could not reach the database" >&2; exit 1; }
  sleep 2
done

# WPRS checks the Postgres TLS certificate against public CAs, and the managed
# database uses its own. stunnel speaks TLS to the database, WPRS talks to it on localhost.
case "$DATABASE_URL" in
  *sslmode=require*)
    db_rest="${DATABASE_URL##*@}"
    db_hostport="${db_rest%%/*}"
    db_host="${db_hostport%:*}"
    db_port="${db_hostport##*:}"
    [ "$db_port" = "$db_hostport" ] && db_port=5432
    cat > /tmp/stunnel.conf <<EOF
foreground = yes
pid =
syslog = no
debug = err

[postgres]
client = yes
protocol = pgsql
accept = 127.0.0.1:15432
connect = ${db_host}:${db_port}
verifyChain = no
EOF
    stunnel /tmp/stunnel.conf &
    DATABASE_URL="$(printf '%s' "${DATABASE_URL%"$db_rest"}127.0.0.1:15432/${db_rest#*/}" | sed 's/sslmode=require/sslmode=disable/')"
    ;;
esac
case "$DATABASE_URL" in *\?*) sep='&' ;; *) sep='?' ;; esac
DATABASE_URL="${DATABASE_URL}${sep}options=-c%20search_path%3Dwprs"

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
