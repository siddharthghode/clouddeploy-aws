# AWS Cost Estimation & Cleanup Procedures

> **Note**: Exact pricing varies by AWS region and Free Tier eligibility. Figures below are approximate `us-east-1` on-demand estimates to help prevent unexpected billing.

## Monthly Cost Estimate (Default Cost-Conscious Configuration)

| AWS Resource | Default Config | AWS Free Tier (First 12 Mo) | Post-Free Tier Estimate | Notes |
| --- | --- | --- | --- | --- |
| **EC2 Instance** | `t3.micro` (1 instance, 730 hrs/mo) | 750 hrs/mo Free Tier eligible | ~$7.59 / mo | Stop instance when idle if not needed 24/7 |
| **EBS Root Volume** | 20 GiB `gp3`, encrypted | 30 GiB EBS Free Tier eligible | ~$1.60 / mo | `$0.08 / GB-month` |
| **Public IPv4 Address** | 1 dynamic public IPv4 on EC2 | 750 hrs/mo Free Tier (EC2) | ~$3.65 / mo | `$0.005 / hr` since Feb 2024 |
| **Amazon S3** | Uploads + compressed backups | 5 GB Standard Free Tier | ~$0.02 - $0.50 / mo | Lifecycle expires old backups |
| **NAT Gateway** | **Disabled** (`enable_nat_gateway = false`) | Not included | **$0.00 / mo** | Enabling adds ~$32.85/mo + data |
| **VPC, Subnets, IGW, SGs, IAM** | Standard resources | Free | **$0.00 / mo** | No hourly charge |
| **Estimated Total** | | **~$0 - $3 / mo** | **~$13 - $14 / mo** | |

---

## Complete Teardown & Cleanup

### 1. Local Docker Cleanup

Stop containers while keeping database data:
```bash
./scripts/cleanup.sh --target local
```

Stop containers **and delete all local Docker volumes** (PostgreSQL data, static files, certs):
```bash
./scripts/cleanup.sh --target local --volumes
```

### 2. AWS Infrastructure Teardown

1. If you have backups or uploads in S3 you want to keep, download them first:
   ```bash
   aws s3 sync s3://<your-bucket-name> ./local-archive/
   ```
2. If you want Terraform to delete the S3 bucket and it contains versioned objects, either empty it via AWS CLI/Console or set `s3_force_destroy = true` in `terraform/terraform.tfvars` and apply once before destroying.
3. Destroy all Terraform-managed resources:
   ```bash
   ./scripts/cleanup.sh --target aws
   ```
4. Verify in the AWS Console (EC2, VPC, S3, IAM) that zero billable resources remain (especially EBS volumes, Elastic IPs, and NAT Gateways).
