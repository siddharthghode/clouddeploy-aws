#!/usr/bin/env bash
# =============================================================================
# Initialize, Validate, Plan, and Optionally Apply Terraform Infrastructure
# Usage: ./scripts/init_infra.sh [--apply]
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TF_DIR="${PROJECT_ROOT}/terraform"
APPLY=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --apply)
      APPLY=true
      shift
      ;;
    -h|--help)
      echo "Usage: $0 [--apply]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

for cmd in terraform aws; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "ERROR: Required command '$cmd' is not installed." >&2
    exit 1
  fi
done

if [[ ! -f "${TF_DIR}/terraform.tfvars" ]]; then
  echo "ERROR: ${TF_DIR}/terraform.tfvars not found." >&2
  echo "Copy terraform/terraform.tfvars.example to terraform/terraform.tfvars and customize it first." >&2
  exit 1
fi

echo "[init_infra] Verifying AWS caller identity..."
aws sts get-caller-identity >/dev/null

cd "$TF_DIR"

echo "[init_infra] Checking Terraform formatting..."
terraform fmt -check -recursive

echo "[init_infra] Initializing Terraform providers and modules..."
terraform init -input=false

echo "[init_infra] Validating Terraform configuration..."
terraform validate

echo "[init_infra] Generating execution plan..."
terraform plan -out=tfplan -input=false

if [[ "$APPLY" == "true" ]]; then
  read -r -p "Apply this Terraform plan to AWS? (yes/no): " confirm
  if [[ "$confirm" == "yes" ]]; then
    terraform apply -input=false tfplan
    echo "[init_infra] Infrastructure provisioned. Outputs:"
    terraform output
  else
    echo "[init_infra] Apply cancelled."
  fi
else
  echo "[init_infra] Plan saved to terraform/tfplan. Run '$0 --apply' or 'terraform apply tfplan' to provision."
fi
