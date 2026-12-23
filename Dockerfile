# SolidInvoice — Railway wrapper
#
# Upstream: SolidInvoice/SolidInvoice (MIT), 1k+ GitHub stars.
# Self-hosted invoicing for freelancers and small businesses:
# clients, quotes, invoices (including recurring), payments, tax
# and discount handling, a REST API, and notifications.
#
# Pin: digest of upstream's official `solidinvoice/solidinvoice:3.1.4`
# image (pushed 2026-12-01). Digest-only FROM (no tag): Railpack
# fails to detect a Dockerfile whose FROM carries both a tag and a
# digest, so the digest-only form is required for redeploys to keep
# building (proven 2026-11-05, TimeTagger).
#
# Why this wrapper exists:
# - The image is a single self-contained binary
#   (/usr/local/bin/solidinvoice, FrankenPHP embedded) listening on
#   8765. It honors SOLIDINVOICE_PORT, so the entrypoint maps
#   Railway's injected $PORT onto it — never hardcode PORT.
# - First run normally needs the web install wizard (database,
#   admin user). Upstream ships a CLI installer
#   (`solidinvoice console solidinvoice:install`, the same one its
#   Helm chart runs as a pre-install Job), so the entrypoint runs
#   it on first boot against the Postgres companion with a
#   generated ADMIN_PASSWORD — the deploy form asks for nothing
#   and there is no wizard to race an attacker to. The install is
#   idempotent: `solidinvoice:is-installed` gates it on redeploys.
# - State lives in two places: the Postgres companion (clients,
#   invoices, payments) and /etc/solidinvoice on a volume (Symfony
#   secrets vault + configuration, SOLIDINVOICE_CONFIG_DIR).
# - Recurring tasks and async work (email sending) run inside the
#   container per upstream docs — no separate cron/worker service.
#
# Healthcheck is "/health" — answered by the embedded Caddyfile
# with 200 OK, unauthenticated. No Docker HEALTHCHECK: Railway's
# external healthcheckPath is the probe.
#
# Memory: a single PHP binary plus Postgres. Hobby plan or above.

# solidinvoice/solidinvoice:3.1.4 (2026-12-01)
FROM solidinvoice/solidinvoice@sha256:26d4ce1aede1041fbd2f79b4c7957fe1b83664ed23ec239fc24aab2e77455021

LABEL org.opencontainers.image.source="https://github.com/INAPP-Mobile/solidinvoice"

# Railway mounts persistent volumes root-owned. The stock image
# already runs as root, so /etc/solidinvoice stays writable.
USER root

COPY entrypoint.sh /railway-entrypoint.sh
RUN chmod +x /railway-entrypoint.sh

EXPOSE 8765

ENTRYPOINT ["/railway-entrypoint.sh"]
