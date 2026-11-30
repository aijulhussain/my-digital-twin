#!/usr/bin/env bash
# Deploy the Digital Twin (Lambda + Terraform infra + frontend).
# Usage: ./scripts/deploy.sh [dev|test|prod] [project_name]
set -euo pipefail

ENVIRONMENT="${1:-dev}"
PROJECT_NAME="${2:-twin}"

if [[ ! "$ENVIRONMENT" =~ ^(dev|test|prod)$ ]]; then
  echo "Error: invalid environment '$ENVIRONMENT' (expected dev, test or prod)" >&2
  exit 1
fi

echo "Deploying $PROJECT_NAME to $ENVIRONMENT ..."

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# 0. Pre-flight: Docker is needed to build the Lambda package
if ! docker info > /dev/null 2>&1; then
  echo "Error: Docker is not running." >&2
  exit 1
fi

# 1. Build Lambda package
echo "Building Lambda package..."
cd "$ROOT_DIR/backend"
uv run deploy.py

# 2. Terraform workspace & apply
cd "$ROOT_DIR/terraform"
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}"
AWS_REGION="${DEFAULT_AWS_REGION:-us-east-1}"

terraform init -input=false \
  -backend-config="bucket=twin-terraform-state-${AWS_ACCOUNT_ID}" \
  -backend-config="key=${ENVIRONMENT}/terraform.tfstate" \
  -backend-config="region=${AWS_REGION}" \
  -backend-config="dynamodb_table=twin-terraform-locks" \
  -backend-config="encrypt=true"

terraform workspace select -or-create "$ENVIRONMENT"

TF_VARS=(-var="project_name=$PROJECT_NAME" -var="environment=$ENVIRONMENT")
if [[ "$ENVIRONMENT" == "prod" && -f prod.tfvars ]]; then
  TF_VARS=(-var-file=prod.tfvars "${TF_VARS[@]}")
fi
terraform apply "${TF_VARS[@]}" -auto-approve

API_URL="$(terraform output -raw api_gateway_url)"
FRONTEND_BUCKET="$(terraform output -raw s3_frontend_bucket)"
CUSTOM_URL="$(terraform output -raw custom_domain_url 2>/dev/null || true)"

# 3. Build + deploy frontend
cd "$ROOT_DIR/frontend"
echo "Setting API URL for production..."
printf 'NEXT_PUBLIC_API_URL=%s\n' "$API_URL" > .env.production

npm ci
npm run build
aws s3 sync ./out "s3://${FRONTEND_BUCKET}/" --delete

# 4. Final summary
CF_URL="$(terraform -chdir="$ROOT_DIR/terraform" output -raw cloudfront_url)"
echo "Deployment complete!"
echo "CloudFront URL : $CF_URL"
if [[ -n "$CUSTOM_URL" ]]; then
  echo "Custom domain  : $CUSTOM_URL"
fi
echo "API Gateway    : $API_URL"
