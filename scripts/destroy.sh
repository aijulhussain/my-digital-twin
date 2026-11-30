#!/usr/bin/env bash
# Destroy a Digital Twin environment.
# Usage: ./scripts/destroy.sh <dev|test|prod> [project_name]
set -euo pipefail

ENVIRONMENT="${1:-}"
PROJECT_NAME="${2:-twin}"

if [[ ! "$ENVIRONMENT" =~ ^(dev|test|prod)$ ]]; then
  echo "Error: invalid environment '$ENVIRONMENT'" >&2
  echo "Usage: $0 <dev|test|prod> [project_name]" >&2
  exit 1
fi

echo "Preparing to destroy $PROJECT_NAME-$ENVIRONMENT infrastructure..."

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR/terraform"

AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}"
AWS_REGION="${DEFAULT_AWS_REGION:-us-east-1}"

echo "Initializing Terraform with S3 backend..."
terraform init -input=false \
  -backend-config="bucket=twin-terraform-state-${AWS_ACCOUNT_ID}" \
  -backend-config="key=${ENVIRONMENT}/terraform.tfstate" \
  -backend-config="region=${AWS_REGION}" \
  -backend-config="dynamodb_table=twin-terraform-locks" \
  -backend-config="encrypt=true"

if ! terraform workspace list | grep -qw "$ENVIRONMENT"; then
  echo "Error: workspace '$ENVIRONMENT' does not exist" >&2
  terraform workspace list
  exit 1
fi
terraform workspace select "$ENVIRONMENT"

# Terraform can't delete non-empty buckets, so empty them first
echo "Emptying S3 buckets..."
for BUCKET in "${PROJECT_NAME}-${ENVIRONMENT}-frontend-${AWS_ACCOUNT_ID}" \
              "${PROJECT_NAME}-${ENVIRONMENT}-memory-${AWS_ACCOUNT_ID}"; do
  if aws s3api head-bucket --bucket "$BUCKET" > /dev/null 2>&1; then
    echo "  Emptying $BUCKET..."
    aws s3 rm "s3://$BUCKET" --recursive
  else
    echo "  $BUCKET not found, skipping"
  fi
done

echo "Running terraform destroy..."
TF_VARS=(-var="project_name=$PROJECT_NAME" -var="environment=$ENVIRONMENT")
if [[ "$ENVIRONMENT" == "prod" && -f prod.tfvars ]]; then
  TF_VARS=(-var-file=prod.tfvars "${TF_VARS[@]}")
fi
terraform destroy "${TF_VARS[@]}" -auto-approve

echo "Infrastructure for $ENVIRONMENT has been destroyed!"
