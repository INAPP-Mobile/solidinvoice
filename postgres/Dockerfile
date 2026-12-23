# PostgreSQL 16 companion for the SolidInvoice Railway template.
#
# Constants are baked as ENV because Railway's `templates create`
# only carries ${{...}} expressions into template defaults — literals
# would land on the deploy form as required fields. The only variable
# on this service is POSTGRES_PASSWORD (${{secret(32)}}), which the
# solidinvoice service references as ${{postgres.POSTGRES_PASSWORD}}.
#
# PGDATA is a SUBDIR of the mount because initdb refuses a volume
# mount point directly (it contains lost+found). Digest reused from
# the proven HedgeDoc/Huginn/Etherpad/NodeBB companion (postgres:16).
FROM docker.io/library/postgres@sha256:ca0bd484cb98bf4b24eb1010e73fb3fcbd6714d240fbc1a10eea5b7dbecb641d

# POSTGRES_DB stays the default `postgres`: SolidInvoice's CLI
# installer creates the `solidinvoice` database itself and aborts
# (while still exiting 0) if it already exists — proven in e2e
# 2026-12-23. The solidinvoice user is the cluster superuser, so
# it can create the database.
ENV PGDATA=/var/lib/postgresql/data/pgdata \
    POSTGRES_USER=solidinvoice \
    POSTGRES_DB=postgres

LABEL org.opencontainers.image.source="https://github.com/INAPP-Mobile/solidinvoice"
