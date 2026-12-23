# Deploy and Host

[![Deploy on Railway](https://railway.app/button.svg)](https://railway.com/deploy/solidinvoice?utm_campaign=solidinvoice)

![SolidInvoice dashboard (upstream screenshot)](https://raw.githubusercontent.com/INAPP-Mobile/solidinvoice/main/assets/dashboard.png)

SolidInvoice is self-hosted invoicing for freelancers and small businesses (MIT) — clients, quotes, invoices including recurring billing, payments, and tax/discount handling, without a per-seat SaaS subscription. One click deploys the app with a Postgres companion, a generated admin password, and nothing to type on the deploy form.

## About Hosting

This template wraps the official upstream images, pinned by digest: `solidinvoice/solidinvoice` v3.1.4 (a single self-contained binary with FrankenPHP embedded) and PostgreSQL 16, wired over Railway private networking.

What gets deployed:

- **solidinvoice** — app + dashboard, volume at `/etc/solidinvoice` (secrets vault + configuration), public domain, healthcheck `GET /health`
- **postgres** — clients, invoices, quotes, and payments with its own volume; private networking only, no public domain
- **Zero-field deploy form** — `ADMIN_PASSWORD` is a generated 24-character secret; upstream's CLI installer runs on first boot, so there is no web wizard

After deploying, read `ADMIN_PASSWORD` from the solidinvoice service Variables tab and sign in as `admin@solidinvoice.local`. First login runs a short onboarding (company name and currency, first client, first invoice); change the email and password in the app settings afterwards. To email invoices, set `MAILER_DSN` to your SMTP provider's DSN.

## Why Deploy

- **Own your billing data** — clients, invoices, and payments stay in your own Postgres volume, not a SaaS account.
- **Recurring invoices** — repeating billing runs inside the container; no separate cron or worker service.
- **Quotes to payments** — quotes, invoices, tax/discount rules, and payment tracking in one app.
- **REST API included** — automate invoice creation from your own tools.
- **Pinned and verified** — digest-pinned images, e2e-tested on the real one-click path (install, log in, create a client and invoice, read them back).

## Common Use Cases

- **Freelancers** — professional invoices without a monthly invoicing subscription.
- **Small businesses** — clients, quotes, recurring invoices, and payment tracking in one place.
- **Agencies** — retainers on recurring invoices, quotes before work starts.
- **SaaS exit** — replace a hosted invoicing tool and keep data on infrastructure you control.

## Dependencies for

| Setting | Value |
| --- | --- |
| Runtime | Single self-contained binary (FrankenPHP/PHP embedded) + PostgreSQL 16 |
| Plan | Hobby or above; two small services, two volumes |
| Port | Railway's injected `$PORT`, mapped to `SOLIDINVOICE_PORT` by the entrypoint |
| Persistence | solidinvoice `/etc/solidinvoice` (secrets + config); postgres volume (all billing data) |
| Healthcheck | `GET /health` (unauthenticated, 200 OK) |
| Upstream | `SolidInvoice/SolidInvoice` v3.1.4, MIT |

| Variable | Value | Notes |
| --- | --- | --- |
| `ADMIN_PASSWORD` | `${{secret(24)}}` | Admin password (user `admin@solidinvoice.local`), generated once — read it from the solidinvoice service Variables tab. Change it in the app after first login. |
| `PG_HOST` | `${{postgres.RAILWAY_PRIVATE_DOMAIN}}` | PostgreSQL companion host, auto-wired over private networking. |
| `PG_PASSWORD` | `${{postgres.POSTGRES_PASSWORD}}` | PostgreSQL password, auto-wired from the companion service. |
| `ADMIN_EMAIL` | optional | Admin email for the first-boot installer. Default `admin@solidinvoice.local`. |
| `SOLIDINVOICE_APPLICATION_URL` | optional | Public URL for links in emails; set at install from the Railway domain when available. |
| `MAILER_DSN` / `SOLIDINVOICE_MAILER_SENDER` | optional | Outgoing email for invoice delivery. Unset = mail not delivered; set an SMTP DSN to send invoices. |
| `SOLIDINVOICE_LOCALE` | optional | Interface locale. Default `en`. |

Baked into the image/entrypoint: `SOLIDINVOICE_CONFIG_DIR=/etc/solidinvoice`, database name/user `solidinvoice`, telemetry disabled at install. Derived at boot: `SOLIDINVOICE_PORT` from `$PORT`.

### Deployment Dependencies

- Two Railway services (solidinvoice + postgres), each with a volume.
- A public domain for solidinvoice (Railway provides one) — clients open invoice links over HTTPS.
- The postgres service must stay private-only: never attach a public domain or TCP proxy to it.
