# Troubleshooting Guide

## 1. Nginx Returns `502 Bad Gateway`

**Cause**: Gunicorn (`web`) is still starting, crashed during migrations, or failed to connect to PostgreSQL.

**Checks**:
```bash
docker compose ps
docker compose logs --tail=100 web
docker compose logs --tail=50 db
```
- Confirm `POSTGRES_PASSWORD` in `.env` matches the password initialized in `postgres_data` volume. If you changed `POSTGRES_PASSWORD` after the first volume creation, reset the local DB volume with `docker compose down -v` (destructive to local data) or update the role password inside Postgres.

---

## 2. Django Returns `400 Bad Request` (`DisallowedHost`)

**Cause**: The `Host` header (domain name or EC2 public IP) is missing from `DJANGO_ALLOWED_HOSTS` in `.env`.

**Fix**:
Add the domain/IP to `DJANGO_ALLOWED_HOSTS` in `.env` (comma-separated, no spaces) and recreate `web`:
```bash
docker compose up -d web
```

---

## 3. `/api/health/` Reports S3 `unavailable` or `unhealthy`

**Checks on EC2**:
1. Verify the IAM instance profile is attached:
   ```bash
   TOKEN=$(curl -sX PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60")
   curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/iam/security-credentials/
   ```
2. Verify `AWS_S3_BUCKET_NAME` and `AWS_REGION` in `.env` match Terraform outputs.
3. Verify the container can reach IMDSv2 (`http_put_response_hop_limit = 2` is configured in `terraform/modules/ec2/main.tf` specifically so Docker bridge containers can obtain IAM credentials).

---

## 4. Certbot Let's Encrypt Challenge Fails

**Cause**: DNS `A` record has not propagated to the EC2 IP, or port 80 is blocked, or Nginx is not serving `/.well-known/acme-challenge/`.

**Checks**:
```bash
dig +short api.example.com
curl -I http://api.example.com/nginx-health
```
Ensure the volume prefix in `scripts/setup_ssl.sh` (`COMPOSE_PROJECT_NAME` or repo folder name) matches `docker volume ls | grep certbot`.

---

## 5. Terraform `allowed_ssh_cidr` Validation Error

**Cause**: `terraform/modules/security/variables.tf` intentionally blocks `0.0.0.0/0` for SSH.

**Fix**: Set `allowed_ssh_cidr = "YOUR_IP/32"` in `terraform/terraform.tfvars`, or set `allowed_ssh_cidr = null` and connect via AWS SSM Session Manager.

---

## 6. `terraform destroy` Fails on S3 Bucket

**Cause**: S3 refuses to delete a non-empty bucket (including object versions) when `s3_force_destroy = false`.

**Fix**: Empty the bucket (and object versions) in the AWS Console/CLI first, or set `s3_force_destroy = true` in `terraform/terraform.tfvars`, run `terraform apply`, and then `terraform destroy`.
