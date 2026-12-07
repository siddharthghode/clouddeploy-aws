# Application Deployment & HTTPS Guide

## 1. Environment Configuration (`.env`)

On EC2, `ec2_userdata.sh` generates `/opt/clouddeploy/.env` automatically on first boot. For manual setups or local testing:

```bash
cp .env.example .env
```

Update at minimum:
- `DJANGO_SECRET_KEY`: Random 50+ character secret (`openssl rand -hex 32`).
- `DJANGO_ALLOWED_HOSTS`: Comma-separated domain(s) and/or EC2 public IP.
- `POSTGRES_PASSWORD`: Strong database password (`openssl rand -hex 24`).
- `AWS_S3_BUCKET_NAME`: Output `s3_bucket_name` from Terraform (leave blank for local-only testing).

Never commit `.env` to Git.

---

## 2. Automated Deployment (`scripts/deploy.sh`)

To deploy the latest code from GitHub:

```bash
cd /opt/clouddeploy
./scripts/deploy.sh
```

What `deploy.sh` does:
1. Pulls fast-forward commits from `origin/$GITHUB_BRANCH`.
2. Validates `docker-compose.yml` with `docker compose config --quiet`.
3. Builds the Django image (`Dockerfile`) and recreates updated containers with `docker compose up -d --build --remove-orphans`.
4. Runs `scripts/health_check.sh` to confirm all containers, Nginx, and `/api/health/` are healthy.

Inside the `web` container, `docker/entrypoint.sh`:
1. Waits until PostgreSQL (`db:5432`) accepts TCP connections.
2. Applies migrations (`python manage.py migrate --noinput`).
3. Collects static files (`python manage.py collectstatic --noinput`) into the shared `static_volume`.
4. Starts `gunicorn` with 3 workers on `0.0.0.0:8000`.

---

## 3. Enabling HTTPS

### Option A: Self-Signed TLS (IP-only EC2 or Local Testing)

```bash
./scripts/setup_ssl.sh --mode self-signed --domain <EC2_PUBLIC_IP_OR_LOCALHOST>
```

Test with:

```bash
curl -k https://localhost/api/health/
```

### Option B: Let's Encrypt Certbot (Production Custom Domain)

Prerequisites:
- A domain DNS `A` record pointing to `ec2_public_ip`.
- Port `80` and `443` open in `ec2-web-sg` (already enabled by Terraform).
- Update `DJANGO_ALLOWED_HOSTS` in `.env` to include your domain and restart `web` (`docker compose up -d web`).

Issue the certificate and activate HTTPS:

```bash
./scripts/setup_ssl.sh --mode letsencrypt --domain api.example.com --email you@example.com
```

Add a root cron job on EC2 for automatic renewal and Nginx reload:

```bash
0 3 * * * docker run --rm -v clouddeploy_certbot_www:/var/www/certbot -v clouddeploy_certbot_conf:/etc/letsencrypt certbot/certbot renew --quiet && docker compose -f /opt/clouddeploy/docker-compose.yml exec -T nginx nginx -s reload
```

---

## 4. Database Backups to S3

Run an on-demand backup:

```bash
./scripts/backup.sh
```

Schedule daily backups at 02:00 UTC via `crontab -e`:

```bash
0 2 * * * /opt/clouddeploy/scripts/backup.sh >> /var/log/clouddeploy-backup.log 2>&1
```
