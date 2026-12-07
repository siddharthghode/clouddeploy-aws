# CloudDeploy Architecture

## High-Level Design

CloudDeploy separates cloud infrastructure provisioning (Terraform) from runtime container orchestration (Docker Compose), enforcing defense-in-depth at both the AWS VPC layer and the Docker network layer:

1. **Network Layer (`terraform/modules/vpc`)**:
   - A custom VPC (`10.0.0.0/16`) spans two Availability Zones (`public` and `private` subnets).
   - Public subnets route `0.0.0.0/0` through an Internet Gateway (`IGW`).
   - Private subnets remain isolated by default (`enable_nat_gateway = false`) to avoid unnecessary ~$32/month NAT Gateway charges while providing ready subnet placement for future private RDS/internal services.
2. **Security Layer (`terraform/modules/security`)**:
   - `ec2-web-sg`: Allows inbound HTTP (`80`) for ACME challenges / TLS redirect, HTTPS (`443`) for encrypted API traffic, and SSH (`22`) strictly from `allowed_ssh_cidr` (rejected if `0.0.0.0/0`, or disabled when using AWS SSM).
   - `private-db-sg`: Allows inbound PostgreSQL (`5432`) strictly from `ec2-web-sg`.
3. **Identity & Storage (`terraform/modules/iam`, `terraform/modules/s3`)**:
   - EC2 authenticates to AWS S3 exclusively via an **IAM Role + Instance Profile** and **IMDSv2** (`http_tokens = "required"`). No long-lived AWS access keys are created or stored.
   - The S3 bucket blocks all public access, enables versioning and AES-256 encryption, enforces HTTPS-only requests, and expires old backups via lifecycle policies.
4. **Application & Reverse Proxy Layer (`docker-compose.yml`, `nginx/`, `app/`)**:
   - **Nginx** listens on ports `80` and `443`, terminates TLS, serves static assets, and proxies API requests to **Gunicorn + Django REST Framework** (`web:8000`) over an internal Docker bridge network.
   - **PostgreSQL 16** runs strictly on the `internal` Docker network with **no published host ports**.

---

## Architecture Diagram

```mermaid
flowchart LR
    Client["Client / Operator"] -->|HTTPS :443 / HTTP :80| IGW["AWS Internet Gateway"]
    Admin["Admin IP (/32) or AWS SSM"] -->|SSH :22 or SSM Session| EC2

    subgraph VPC["Custom AWS VPC (10.0.0.0/16)"]
        IGW --> PublicSub["Public Subnets (AZ1 & AZ2)"]
        subgraph PublicSub["Public Subnet"]
            subgraph EC2["EC2 Ubuntu 24.04 LTS (t3.micro + IAM Instance Profile)"]
                Nginx["Nginx Reverse Proxy (:80/:443)"] -->|internal bridge| Django["Django REST API + Gunicorn (:8000)"]
                Django -->|internal bridge :5432| Postgres[("PostgreSQL 16 Container")]
            end
        end
        PrivateSub["Private Subnets (AZ1 & AZ2) - Isolated DB Tier Ready"]
    end

    EC2 -->|IMDSv2 IAM Role over HTTPS| S3[("AWS S3 Bucket: uploads/ & backups/")]
    GitHub["GitHub Repository"] -->|git pull| EC2
```

---

## Request & Backup Data Flows

- **API Request Flow**: `Client` -> `HTTPS (443)` -> `Nginx` -> `http://web:8000` (Gunicorn/Django) -> `db:5432` (PostgreSQL).
- **Artifact Upload Flow**: `Client` -> `POST /api/uploads/` -> `Django` -> `boto3` (reads EC2 IAM role via IMDSv2) -> `S3 (uploads/)`.
- **Database Backup Flow**: `scripts/backup.sh` -> `pg_dump` -> `gzip` -> local retention prune -> `aws s3 cp` (via EC2 IAM role) -> `S3 (backups/)`.
