# WPRS on Rock8Cloud

Run [WPRS](https://github.com/cullenwebber/wprs), WordPress rewritten in Rust, on
[Rock8Cloud](https://rock8.cloud) with a managed PostgreSQL database and S3 media storage.
One click creates the site, the database and the bucket and wires them together.

[![Deploy on Rock8Cloud](https://img.shields.io/badge/Deploy%20on-Rock8Cloud-06b6d4?style=for-the-badge)](https://app.rock8.cloud/login?redirect=%2Fnew-deployment%3Fblueprint%3Dwprs%26utm_source%3Dgithub%26utm_medium%3Dreadme%26utm_campaign%3Dblueprint)

This repository is a thin deploy wrapper. WPRS itself is built and maintained by
[Cullen Webber](https://github.com/cullenwebber) in
[cullenwebber/wprs](https://github.com/cullenwebber/wprs) ([wprs.dev](https://wprs.dev)).
The `Dockerfile` starts from the official WPRS image.

| Layer    | What runs                                                                          |
| -------- | ---------------------------------------------------------------------------------- |
| CMS      | [WPRS](https://github.com/cullenwebber/wprs) official image, pinned by tag          |
| Database | Managed PostgreSQL, via `DATABASE_URL`, in its own `wprs` schema                   |
| Media    | Managed S3 bucket                                                                  |
| Deploy   | [Rock8Cloud](https://rock8.cloud), one Dockerfile service on port 8080              |

## What is in here

- `Dockerfile` extends the official WPRS image with `stunnel4` and `postgresql-client`.
- `entrypoint.sh` writes the WPRS config from environment variables and starts WPRS:
  - creates the `wprs` schema and points WPRS at it, so tables the database already has in
    `public` do not block the installer
  - opens the TLS connection to PostgreSQL through stunnel, because WPRS only accepts
    certificates from public CAs and managed databases use their own
  - derives the WordPress auth keys and salts from `WPRS_SECRET_SEED`, so logins survive deploys
  - stores media in the S3 bucket when the `S3_*` variables are set

## First run

1. Deploy with the button above.
2. Open `/wp-admin/install.php` on your site URL right away and create the admin account.
   Until you do, whoever opens the installer first becomes the site owner.

## Environment variables

Rock8Cloud sets all of these when you deploy the blueprint.

| Variable           | Purpose                                                   |
| ------------------ | --------------------------------------------------------- |
| `DATABASE_URL`     | PostgreSQL connection URL                                 |
| `WPRS_SITE_URL`    | Public URL of the site                                    |
| `WPRS_SECRET_SEED` | Seed for the auth keys and salts. Changing it signs everyone out |
| `S3_ENDPOINT`, `S3_BUCKET`, `S3_REGION`, `S3_FORCE_PATH_STYLE`, `S3_ACCESS_KEY`, `S3_SECRET_KEY` | Media bucket |
| `WPRS_DB_POOL_MAX` | Optional. Database pool size, default 16                  |

## What works

Block themes (`theme.json` and HTML templates) work as they are. PHP plugins and classic PHP
themes do not run, because there is no PHP. Plugins are Rust crates built with `wprs-sdk`.
Mail is only written to a log inside the container.

## Updating WPRS

Change the image tag in the `Dockerfile` to a newer
[release](https://github.com/cullenwebber/wprs/releases) and push.

## Run it locally

```sh
docker build -t wprs-site .
docker run --rm -p 8080:8080 \
  -e DATABASE_URL='postgres://user:pass@host.docker.internal:5432/wprs' \
  -e WPRS_SITE_URL=http://localhost:8080 \
  -e WPRS_SECRET_SEED=change-me \
  wprs-site
```

Without the `S3_*` variables, uploads stay on the container disk.

## Credits and license

WPRS is created by [Cullen Webber](https://github.com/cullenwebber) and licensed under
GPL-2.0-or-later. Questions about WPRS itself belong in its
[issue tracker](https://github.com/cullenwebber/wprs/issues). This wrapper only adds the files
needed to deploy it on Rock8Cloud.
