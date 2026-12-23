#!/bin/sh
# SolidInvoice Railway entrypoint.
#
# 1. Map Railway's injected $PORT onto SOLIDINVOICE_PORT (the
#    binary's own port knob; default 8765).
# 2. On first boot, run upstream's CLI installer against the
#    Postgres companion so there is no web wizard: admin user is
#    created with the generated ADMIN_PASSWORD.
#    - Wait for Postgres to accept TCP connections first: an
#      installer attempt against a not-ready database can write
#      partial config (the app then reports "installed" while
#      still serving the web wizard — proven in e2e 2026-12-23).
#    - Gate on our own success marker on the volume, not on
#      `solidinvoice:is-installed`, for the same reason. The
#      marker is only written after the installer exits 0.
#    If the installer still fails, start the server anyway — the
#    web wizard remains as the fallback first-run path.
# 3. Exec the server with --disable-https (Railway's edge
#    terminates TLS; the container serves plain HTTP).

set -u

export SOLIDINVOICE_PORT="${PORT:-8765}"
# Point the app at the Postgres companion via env (real env vars
# override the secrets vault). Without this, the CLI installer
# writes the pgsql URL to the vault but its migration/admin steps
# still run against the default SQLite connection in the same
# process — install "succeeds", the web app then boots against an
# empty Postgres and serves the wizard (proven in e2e 2026-12-23).
if [ -n "${PG_PASSWORD:-}" ]; then
    export SOLIDINVOICE_DATABASE_URL="pgsql://solidinvoice:${PG_PASSWORD}@${PG_HOST:-postgres}:5432/solidinvoice"
fi
mkdir -p /etc/solidinvoice
MARKER=/etc/solidinvoice/.railway-installed

if [ -f "$MARKER" ]; then
    echo "SolidInvoice already installed; skipping CLI installer."
    # Apply any pending migrations (version bumps, or a database
    # volume that was recreated under an existing config volume).
    # Idempotent; failure is non-fatal — the server still starts.
    /usr/local/bin/solidinvoice console doctrine:migrations:migrate \
        --no-interaction --allow-no-migration --no-ansi || \
        echo "WARNING: database migrations did not complete."
else
    echo "Waiting for Postgres at ${PG_HOST:-postgres}:5432..."
    attempt=1
    while [ "$attempt" -le 60 ]; do
        if nc -z -w 2 "${PG_HOST:-postgres}" 5432 2>/dev/null; then
            echo "Postgres is accepting connections."
            break
        fi
        attempt=$((attempt + 1))
        sleep 5
    done

    echo "Running SolidInvoice CLI installer..."
    APP_URL_ARG=""
    if [ -n "${RAILWAY_PUBLIC_DOMAIN:-}" ]; then
        APP_URL_ARG="--application-url=https://${RAILWAY_PUBLIC_DOMAIN}"
    fi
    attempt=1
    while [ "$attempt" -le 30 ]; do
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
            --no-interaction --no-ansi && \
        /usr/local/bin/solidinvoice console solidinvoice:is-installed \
            --no-ansi --no-interaction >/dev/null 2>&1; then
            # The installer binary can exit 0 even when a step
            # aborted (proven in e2e 2026-12-23), so success is
            # judged by the installed flag in a fresh process —
            # it is only written after migrations + admin creation.
            echo "SolidInvoice CLI installer succeeded."
            touch "$MARKER"
            break
        fi
        echo "Installer attempt $attempt failed; retrying in 10s..."
        attempt=$((attempt + 1))
        sleep 10
    done
    if [ ! -f "$MARKER" ]; then
        echo "WARNING: CLI installer did not succeed; starting server so the web wizard can be used."
    fi
fi

# The web kernel does not pick up the installed flag from the
# secrets vault in this image (console `is-installed` sees it, the
# web app still serves the wizard — proven in e2e 2026-12-23), so
# assert it via env once installation is confirmed by the marker.
if [ -f "$MARKER" ]; then
    export SOLIDINVOICE_INSTALLED=1
fi

if [ -n "${SI_DEBUG:-}" ]; then
    echo "SI_DEBUG config dir:"; ls -la /etc/solidinvoice
    /usr/local/bin/solidinvoice console doctrine:query:sql \
        "SELECT email, enabled, verified FROM users" --no-ansi || true
    /usr/local/bin/solidinvoice console doctrine:query:sql \
        "SELECT column_name, data_type, is_nullable, column_default FROM information_schema.columns WHERE table_name='users' ORDER BY ordinal_position" --no-ansi || true
    /usr/local/bin/solidinvoice console security:hash-password testpass123 --no-ansi || true
    /usr/local/bin/solidinvoice console solidinvoice:is-installed --no-ansi \
        && echo "SI_DEBUG is-installed: yes" || echo "SI_DEBUG is-installed: no"
fi

exec /usr/local/bin/solidinvoice run --disable-https
