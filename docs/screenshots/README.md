# Deployment Screenshots Checklist

This folder is reserved for real screenshots captured during live AWS provisioning and deployment verification. Do not add synthetic or mocked screenshots.

Recommended captures after deploying to AWS:

1. `01-terraform-apply-outputs.png` — Terminal output of `./scripts/init_infra.sh --apply` showing VPC, EC2, IAM, and S3 outputs.
2. `02-aws-vpc-subnets.png` — AWS VPC Console showing custom VPC, public/private subnets, IGW, and route tables.
3. `03-ec2-iam-role.png` — EC2 instance details showing attached IAM instance profile and IMDSv2 enforced.
4. `04-docker-compose-ps.png` — `docker compose ps` on EC2 showing `db`, `web`, and `nginx` in `(healthy)` state.
5. `05-https-api-health.png` — Browser or `curl` response from `https://<domain>/api/health/` showing HTTP 200 with healthy DB and S3.
6. `06-s3-backups.png` — AWS S3 Console showing encrypted database backup `.sql.gz` files under `backups/`.
