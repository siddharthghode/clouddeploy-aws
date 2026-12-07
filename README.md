# CloudDeploy — Automated AWS Infrastructure & Application Deployment Platform

CloudDeploy is a production-style DevOps platform that provisions AWS infrastructure with modular **Terraform**, deploys a containerized **Django REST API** backed by **PostgreSQL**, terminates TLS at an **Nginx** reverse proxy, and integrates with **AWS S3** using **EC2 IAM Instance Profiles** (zero static AWS access keys).

---

## Key Capabilities

- **Modular Terraform AWS Infrastructure** (`terraform/modules/`):
  - Custom VPC (`10.0.0.0/16`) across two Availability Zones with public/private subnets, Internet Gateway, and route tables.
  - Optional NAT Gateway disabled by default (`enable_nat_gateway = false`) to avoid ~$32/month idle costs.
  - Least-privilege Security Groups (`ec2-web-sg` for ports 80/443 and optional restricted SSH; `private-db-sg` allowing port 5432 only from EC2).
  - Encrypted, versioned, private S3 bucket enforcing HTTPS-only transport and lifecycle retention rules.
  - EC2 IAM Role & Instance Profile scoped strictly to the project S3 bucket (plus optional AWS SSM Session Manager for keyless shell access).
  - Ubuntu 24.04 LTS EC2 (`t3.micro` Free Tier default) with IMDSv2 enforced and encrypted `gp3` EBS volume.
- **Containerized Django REST API** (`app/`, `Dockerfile`, `docker-compose.yml`):
  - `GET /api/health/` — verifies PostgreSQL (`SELECT 1`) and S3 IAM connectivity.
  - `GET/POST/PATCH/DELETE /api/deployments/` — tracks deployment records in PostgreSQL.
  - `GET/POST /api/uploads/` — uploads artifacts to S3 via `boto3` default credential chain.
  - Non-root Gunicorn container, PostgreSQL isolated on an internal Docker bridge network (no public ports), and `unless-stopped` restart policies.
- **Nginx Reverse Proxy & HTTPS Workflow** (`nginx/`, `scripts/setup_ssl.sh`):
  - Supports both **Let's Encrypt Certbot** (for custom domains) and **self-signed TLS** (for immediate IP-based or local HTTPS testing).
- **Bash Automation & CI** (`scripts/`, `.github/workflows/ci.yml`):
  - Automated infrastructure initialization, EC2 Docker installation, GitHub-driven deployment, health checking, PostgreSQL-to-S3 backups, and teardown.

---

## Project Structure

```text
clouddeploy-aws/
├── .github/workflows/ci.yml       # CI pipeline (Django tests, Bash lint, Compose & Terraform checks)
├── app/                           # Django REST API source code & unit tests
├── docker/entrypoint.sh           # Container DB wait, migrations, collectstatic
├── docs/                          # Architecture, setup, deployment, troubleshooting, cost guides
│   └── screenshots/               # Real deployment verification screenshots folder
├── nginx/                         # Nginx global config, HTTP bootstrap & HTTPS templates
├── scripts/                       # Automation scripts (infra, Docker, deploy, SSL, backup, cleanup)
├── terraform/                     # Root Terraform configuration & reusable modules
│   └── modules/
│       ├── ec2/
│       ├── iam/
│       ├── s3/
│       ├── security/
│       └── vpc/
├── tests/                         # Infrastructure/security static tests & live stack verification
├── .env.example                   # Environment variable template (never commit .env)
├── .gitignore
├── Dockerfile
├── docker-compose.yml
└── README.md
```

---

## Quick Start (Local Docker Verification)

```bash
# 1. Copy environment template and set strong local passwords
cp .env.example .env

# 2. Build and start PostgreSQL, Django API, and Nginx
docker compose up -d --build

# 3. Optional: enable self-signed HTTPS on localhost
./scripts/setup_ssl.sh --mode self-signed --domain localhost

# 4. Run automated health checks
./scripts/health_check.sh
```

---

## Quick Start (AWS Provisioning & Deployment)

1. Configure variables:
   ```bash
   cp terraform/terraform.tfvars.example terraform/terraform.tfvars
   # Edit terraform/terraform.tfvars (set allowed_ssh_cidr to your /32 IP or null for SSM)
   ```
2. Provision AWS resources:
   ```bash
   ./scripts/init_infra.sh --apply
   ```
3. Connect via AWS SSM (keyless) or SSH, configure `/opt/clouddeploy/.env`, and run:
   ```bash
   ./scripts/deploy.sh
   ./scripts/setup_ssl.sh --mode letsencrypt --domain api.example.com --email you@example.com
   ```

---

## Documentation Index

- [Architecture & Diagrams](docs/architecture.md)
- [AWS Infrastructure Setup Guide](docs/infrastructure-setup.md)
- [Application Deployment & HTTPS Guide](docs/deployment-guide.md)
- [Troubleshooting Guide](docs/troubleshooting.md)
- [AWS Cost Estimation & Cleanup Guide](docs/cost-and-cleanup.md)
- [Screenshots Checklist](docs/screenshots/README.md)
