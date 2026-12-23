# SolidInvoice

SolidInvoice is self-hosted invoicing for freelancers and small
businesses: clients, quotes, invoices (including recurring),
payments, tax and discount handling, a REST API, and notifications —
without a per-seat SaaS subscription or your billing data in
someone else's cloud.

[![Deploy on Railway](https://railway.app/button.svg)](https://railway.com/deploy/solidinvoice?utm_campaign=solidinvoice)

![SolidInvoice dashboard](assets/dashboard.png)

*Screenshot from the upstream project
([SolidInvoice/SolidInvoice](https://github.com/SolidInvoice/SolidInvoice)).*

## Deploy and Host

Two services, zero fields to fill in. The template generates your
admin password at deploy and installs itself on first boot: after
the service is up, open its **Variables** tab, read
`ADMIN_PASSWORD`, and sign in as **`admin@solidinvoice.local`** with
that password. First login runs a short onboarding (company name
and currency, first client, first invoice). Change the email and
password in the app settings afterwards.

What gets deployed:

- **solidinvoice** — official upstream image v3.1.4, pinned by
  digest; volume at `/etc/solidinvoice` (secrets vault +
  configuration), public domain, healthcheck `GET /health`
- **postgres** — PostgreSQL 16 companion with its own volume;
  clients, invoices, and payments live here; private networking
  only, no public domain
- **No install wizard** — upstream's CLI installer runs on first
  boot against the Postgres companion with the generated
  `ADMIN_PASSWORD`, so there is no setup race and nothing to type

## Why Deploy

- **Own your billing data** — clients, invoices, and payments stay
  in your own Postgres volume, not a SaaS account.
- **Recurring invoices** — set up repeating billing once; recurring
  tasks and email sending run inside the container, no separate
  cron or worker service to babysit.
- **Quotes to payments** — quotes, invoices, tax/discount rules,
  and payment tracking (Payum gateways) in one app.
- **REST API** — automate invoice creation from your own tools.
- **Pinned and verified** — digest-pinned images, e2e-tested on the
  real one-click path (install, log in, create a client and an
  invoice, read them back).

## Common Use Cases

- **Freelancers** — send professional invoices without a monthly
  invoicing subscription.
- **Small businesses** — clients, quotes, recurring invoices, and
  payment tracking in one place.
- **Agencies** — retainers on recurring invoices, quotes before
  work starts.
- **SaaS exit** — replace a hosted invoicing tool and keep the
  data on infrastructure you control.

## Configuration

Every variable the deployment consumes. All three are generated or
auto-wired by the template, so the deploy form asks for nothing.

| Variable | Value | Notes |
| --- | --- | --- |
| `ADMIN_PASSWORD` | `${{secret(24)}}` | Admin account password (user `admin@solidinvoice.local`), generated once — read it from the solidinvoice service Variables tab. Only read by the first-boot installer; change the password in the app afterwards. |
| `PG_HOST` | `${{postgres.RAILWAY_PRIVATE_DOMAIN}}` | PostgreSQL companion host, auto-wired over private networking. |
| `PG_PASSWORD` | `${{postgres.POSTGRES_PASSWORD}}` | PostgreSQL password, auto-wired from the companion service. |
| `ADMIN_EMAIL` | optional | Admin email for the first-boot installer. Default `admin@solidinvoice.local`. |
| `SOLIDINVOICE_APPLICATION_URL` | optional | Public URL of the instance, for links in emails. Set at install from the Railway domain when available. |
| `MAILER_DSN` / `SOLIDINVOICE_MAILER_SENDER` | optional | Outgoing email (invoice delivery, notifications). Unset = mail is not delivered; configure an SMTP DSN to send invoices by email. |
| `SOLIDINVOICE_LOCALE` | optional | Interface locale. Default `en`. |

Baked into the image/entrypoint: `SOLIDINVOICE_CONFIG_DIR=/etc/solidinvoice`,
database name/user `solidinvoice`, telemetry disabled at install.
Derived at boot: `SOLIDINVOICE_PORT` from Railway's injected `$PORT`.

### Deployment Dependencies

| Setting | Value |
| --- | --- |
| Runtime | Single self-contained binary (FrankenPHP/PHP 8.4 embedded) + PostgreSQL 16 |
| Plan | Hobby or above; two small services, two volumes |
| Port | Railway's injected `$PORT`, mapped to `SOLIDINVOICE_PORT` by the entrypoint |
| Persistence | solidinvoice `/etc/solidinvoice` (secrets + config); postgres volume (all billing data) |
| Healthcheck | `GET /health` (unauthenticated, 200 OK) |
| Upstream | `SolidInvoice/SolidInvoice` v3.1.4, MIT |

- The postgres service must stay private-only: never attach a
  public domain or TCP proxy to it.
- To send invoices by email, set `MAILER_DSN` to your SMTP
  provider's DSN after deploy.
