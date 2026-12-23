#!/bin/sh
# SolidInvoice Railway entrypoint.
#
# 1. Map Railway's injected $PORT onto SOLIDINVOICE_PORT (the
#    binary's own port knob; default 8765).
# 2. On first boot, run upstream's CLI installer against the
#    Postgres companion so there is no web wizard: admin user is
#    created with the generated ADMIN_PASSWORD. Postgres may not
#    be accepting connections yet, so retry for a few minutes.
#    `solidinvoice:is-installed` makes this a no-op on redeploys.
#    If the installer still fails, start the server anyway — the
#    web wizard remains as the fallback first-run path.
# 3. Exec the server with --disable-https (Railway's edge
#    terminates TLS; the container serves plain HTTP).

set -u

export SOLIDINVOICE_PORT="${PORT:-8765}"
mkdir -p /etc/solidinvoice

if /usr/local/bin/solidinvoice console solidinvoice:is-installed --no-ansi --no-interaction >/dev/null 2>&1; then
    echo "SolidInvoice already installed; skipping CLI installer."
else
    echo "SolidInvoice not installed yet; running CLI installer..."
    APP_URL_ARG=""
    if [ -n "${RAILWAY_PUBLIC_DOMAIN:-}" ]; then
        APP_URL_ARG="--application-url=https://${RAILWAY_PUBLIC_DOMAIN}"
    fi
    attempt=1
    while [ "$attempt" -le 60 ]; do
        # shellcheck disable=SC2086
        if /usr/local/bin/solidinvoice console solidinvoice:install \
            --database-driver=pdo_pgsql \
            --database-host="${PG_HOST:-postgres}" \
            --database-port=5432 \
            --database-name=solidinvoice \
            --database-user=solidinvoice \
            --database-password="${PG_PASSWORD:-}" \
            --locale=en \
            --admin-email="${ADMIN_EMAIL:-admin@solidinvoice.local}" \
            --admin-password="${ADMIN_PASSWORD:-}" \
            --disable-telemetry \
            $APP_URL_ARG \
            --no-interaction --no-ansi; then
            echo "SolidInvoice CLI installer succeeded."
            break
        fi
        echo "Installer attempt $attempt failed (database may not be ready); retrying in 5s..."
        attempt=$((attempt + 1))
        sleep 5
    done
    if [ "$attempt" -gt 60 ]; then
        echo "WARNING: CLI installer did not succeed; starting server so the web wizard can be used."
    fi
fi

exec /usr/local/bin/solidinvoice run --disable-https
