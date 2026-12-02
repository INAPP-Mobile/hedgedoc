# HedgeDoc 1.12.3 wrapper for Railway (one-click template).
#
# Upstream: hedgedoc/hedgedoc, AGPL-3.0, 7,534 stars, actively maintained
# (1.12.3 released 2026-11-27, repo pushed 2026-12-02). Real-time
# collaborative Markdown notes with live preview, slide mode, and image
# uploads — the self-hosted HackMD successor. The template ships two
# services from this repo: the HedgeDoc app and a PostgreSQL 16
# companion (see postgres/Dockerfile).
#
# Pin: manifest-list digest for the 1.12.3 tag (amd64 image
# sha256:5471a9bf1b9e187df29de9e0a910c9490ea2281f839fefdcf57c7a19dd782250).
# Digest-only refs (no tag) — Railpack 0.43.0 fails to detect a
# Dockerfile whose FROM carries both a tag and a digest (proven
# 2026-11-05, TimeTagger).
#
# PORT: HedgeDoc 1.x reads its listen port from the CMD_PORT env var
# (lib/config/environment.js: `port: toIntegerConfig(process.env.CMD_PORT)`,
# default 3000). The wrapper entrypoint exports CMD_PORT=$PORT on every
# boot, so Railway's injected PORT is honored (never hardcoded).
#
# Public URL: CMD_DOMAIN + CMD_PROTOCOL_USESSL + CMD_URL_ADDPORT are
# re-derived from the live RAILWAY_PUBLIC_DOMAIN on every boot (the
# Spliit/Grist lesson — the first boot may run before any domain
# attaches). Behind Railway's TLS edge the app serves HTTPS with no
# port suffix.
#
# Database: CMD_DB_URL is composed in the entrypoint shell from the
# single-ref companion variables POSTGRES_HOST
# (${{postgres.RAILWAY_PRIVATE_DOMAIN}}) and POSTGRES_PASSWORD
# (${{postgres.POSTGRES_PASSWORD}}) plus baked user/db/port — never
# several ${{...}} refs inside one variable value (Spliit/Huginn
# pattern; ${{postgres.DATABASE_URL}} resolves EMPTY for image-wrapped
# companions, proven 2026-11-21, Huginn).
#
# Session secret: CMD_SESSION_SECRET comes from the generated
# HD_SESSION_SECRET deploy-form field (${{secret(32)}}). The upstream
# default is the literal 'secret' — never ship that.
#
# Uploads: HedgeDoc stores image uploads under ./public/uploads
# (relative to its /hedgedoc working dir). The Railway volume mounts
# directly at /hedgedoc/public/uploads, so uploads survive redeploys.
# The upstream entrypoint chmods the uploads dir to 0700 on every
# start (UPLOADS_MODE); it runs as root, which tolerates Railway's
# root-owned volumes.
#
# First run: local registration is open by default
# (CMD_ALLOW_EMAIL_REGISTER=true upstream default) and needs no email
# verification — the deployer registers the first account in the UI
# and becomes the instance admin. Notes default to private
# (CMD_DEFAULT_PERMISSION=private, baked in the entrypoint) instead of
# the upstream 'editable' default; per-note permissions are changeable
# in the UI.
#
# Entrypoint chain: this wrapper sets env, then execs the upstream
# image entrypoint (/usr/local/bin/docker-entrypoint.sh) with its
# original Cmd (node app.js) so PID 1 stays the app and signals
# propagate. The image runs as root by default (no User set in its
# config), which the wrapper keeps.
#
# Healthcheck is "/" — the landing page returns 200 unauthenticated
# (allowAnonymous defaults true). No Docker HEALTHCHECK: rely on
# Railway's external healthcheckPath.
FROM quay.io/hedgedoc/hedgedoc@sha256:9e5b57ef05b476d2e849042d7915872410a667380c1c29231ff17456e78897a2

USER root

# Deploy-form defaults baked in (the form carries only the generated
# session secret — see template-vars.json). The database user/db and
# the app defaults are baked so the deploy form stays zero-field for
# the deployer; the entrypoint composes CMD_DB_URL from the companion
# references at boot.
ENV CMD_DEFAULT_PERMISSION="private" \
    CMD_ALLOW_EMAIL_REGISTER="true" \
    CMD_IMAGE_UPLOAD_TYPE="filesystem"

COPY entrypoint.sh /railway-entrypoint.sh
RUN chmod +x /railway-entrypoint.sh

EXPOSE 8080

# ENTRYPOINT (not CMD): the upstream image's CMD is `node app.js`.
# Our POSIX shell script derives PORT/domain/DB URL from the live
# Railway environment, then execs the upstream entrypoint with the
# original Cmd.
ENTRYPOINT ["/railway-entrypoint.sh"]

LABEL org.opencontainers.image.source="https://github.com/INAPP-Mobile/hedgedoc"
# Healthcheck note: / is the unauthenticated landing page (200).
