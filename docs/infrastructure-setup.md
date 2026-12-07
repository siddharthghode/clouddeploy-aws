# Infrastructure Setup Guide (AWS & Terraform)

## Prerequisites

1. **AWS Account** with IAM permissions to manage VPC, EC2, IAM, and S3.
2. **AWS CLI v2** authenticated locally via `aws configure` or SSO (`aws sso login`).
3. **Terraform >= 1.5.0** installed locally.
4. *(Optional)* An existing EC2 Key Pair if you want SSH access alongside or instead of AWS SSM Session Manager.

---

## Step 1: Configure Terraform Variables

Copy the example variables file (`.tfvars` files are gitignored so environment-specific IPs or settings stay local):

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Edit `terraform/terraform.tfvars`:

- `allowed_ssh_cidr`: Set to your public IP in `/32` format (find it with `curl -s https://checkip.amazonaws.com`), or leave `null` to disable port 22 and use **AWS Systems Manager Session Manager**.
- `key_name`: Set to your EC2 Key Pair name if using SSH, or `null` for SSM.
- `instance_type`: Defaults to `t3.micro` (Free Tier eligible).
- `enable_nat_gateway`: Defaults to `false` to prevent ~$32/month NAT Gateway charges.
- `s3_force_destroy`: Keep `false` in production to prevent accidental deletion of backups.

---

## Step 2: Initialize, Validate, and Plan

Run the automation script (or execute Terraform commands manually):

```bash
./scripts/init_infra.sh
```

What `init_infra.sh` executes and why:
- `aws sts get-caller-identity`: Confirms active AWS credentials before touching state.
- `terraform fmt -check -recursive`: Enforces consistent HCL formatting.
- `terraform init -input=false`: Downloads the `aws` and `random` providers and links local modules (`vpc`, `security`, `s3`, `iam`, `ec2`).
- `terraform validate`: Verifies syntax, variable types, and cross-module references.
- `terraform plan -out=tfplan`: Produces a deterministic execution plan without mutating AWS.

---

## Step 3: Provision Infrastructure

Review the plan output carefully, then apply:

```bash
./scripts/init_infra.sh --apply
```

Once applied, Terraform prints outputs including:
- `ec2_instance_id`
- `ec2_public_ip`
- `s3_bucket_name`
- `ec2_iam_role_arn`
- `ssm_connect_command`

---

## Step 4: Verify Bootstrap Progress on EC2

During initial boot, `scripts/ec2_userdata.sh` automatically installs Docker, Docker Compose, Git, AWS CLI v2, configures UFW, clones the repository to `/opt/clouddeploy`, generates unique `.env` secrets, creates an initial self-signed TLS certificate, and starts the Compose stack.

Connect using AWS SSM (keyless) or SSH:

```bash
aws ssm start-session --target <ec2_instance_id> --region us-east-1
```

Inspect bootstrap logs on the EC2 host:

```bash
sudo tail -f /var/log/clouddeploy-bootstrap.log
```
