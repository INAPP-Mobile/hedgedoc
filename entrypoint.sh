#!/bin/sh
# Railway entrypoint for HedgeDoc: derive PORT, public domain, and the
# database URL from the live Railway environment, then exec the
# upstream image entrypoint with its original Cmd (node app.js).
#
# - PORT: HedgeDoc 1.x listens on CMD_PORT (default 3000); Railway
#   injects PORT, so export CMD_PORT=$PORT on every boot.
# - Public URL: CMD_DOMAIN / CMD_PROTOCOL_USESSL / CMD_URL_ADDPORT are
#   re-derived from the live RAILWAY_PUBLIC_DOMAIN on every boot (the
#   Spliit/Grist lesson — the first boot may run before a domain
#   attaches, and deriving every boot picks it up later).
# - Database: CMD_DB_URL is composed here in shell from the single-ref
#   companion variables POSTGRES_HOST (${{postgres.RAILWAY_PRIVATE_DOMAIN}})
#   and POSTGRES_PASSWORD (${{postgres.POSTGRES_PASSWORD}}) plus baked
#   user/db/port. Never compose several ${{...}} refs inside one
#   variable value (Spliit/Huginn pattern).
# - Session secret: CMD_SESSION_SECRET comes from the generated
#   HD_SESSION_SECRET deploy-form field (${{secret(32)}}); the upstream
#   default is the literal 'secret'.
# - Notes default to private (CMD_DEFAULT_PERMISSION=private, baked in
#   the Dockerfile) instead of the upstream 'editable' default.
# - Uploads live on the Railway volume mounted at
#   /hedgedoc/public/uploads; the upstream entrypoint chmods it to
#   0700 on every start (UPLOADS_MODE) as root.
# POSIX sh (not bash): the base image's shell is not guaranteed to be
# bash, so this script uses only POSIX constructs.
set -e

PORT="${PORT:-8080}"
export CMD_PORT="$PORT"

if [ -n "$RAILWAY_PUBLIC_DOMAIN" ]; then
  export CMD_DOMAIN="$RAILWAY_PUBLIC_DOMAIN"
  export CMD_PROTOCOL_USESSL=true
  export CMD_URL_ADDPORT=false
fi

if [ -z "$CMD_DB_URL" ]; then
  : "${POSTGRES_HOST:?POSTGRES_HOST (Postgres companion) is not set}"
  : "${POSTGRES_PASSWORD:?POSTGRES_PASSWORD (Postgres companion) is not set}"
  export CMD_DB_URL="postgres://hedgedoc:${POSTGRES_PASSWORD}@${POSTGRES_HOST}:5432/hedgedoc"
fi

: "${HD_SESSION_SECRET:?HD_SESSION_SECRET must be set (generated deploy-form field)}"
export CMD_SESSION_SECRET="$HD_SESSION_SECRET"

mkdir -p /hedgedoc/public/uploads

echo "HedgeDoc booting: port=${CMD_PORT} domain=${CMD_DOMAIN:-localhost} db_host=${POSTGRES_HOST:-(from CMD_DB_URL)}"

exec /usr/local/bin/docker-entrypoint.sh node app.js
