param(
    [string]$Environment = "dev",   # dev | test | prod
    [string]$ProjectName = "twin"
)
$ErrorActionPreference = "Stop"

# Native programs (docker, uv, terraform, npm, aws) don't trigger
# $ErrorActionPreference, so check each one's exit code explicitly.
function Assert-Success([string]$Step) {
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAILED: $Step (exit code $LASTEXITCODE). Stopping." -ForegroundColor Red
        exit $LASTEXITCODE
    }
}

Write-Host "Deploying $ProjectName to $Environment ..." -ForegroundColor Green

# 0. Pre-flight: Docker must be running to build the Lambda package
docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Docker is not running. Start Docker Desktop, wait until it says 'Engine running', then re-run this script." -ForegroundColor Red
    exit 1
}

# 1. Build Lambda package
Set-Location (Split-Path $PSScriptRoot -Parent)   # project root
Write-Host "Building Lambda package..." -ForegroundColor Yellow
Set-Location backend
uv run deploy.py
Assert-Success "Lambda package build"
Set-Location ..

# 2. Terraform workspace & apply
Set-Location terraform
$awsAccountId = aws sts get-caller-identity --query Account --output text
$awsRegion = if ($env:DEFAULT_AWS_REGION) { $env:DEFAULT_AWS_REGION } else { "us-east-1" }
terraform init -input=false `
  -backend-config="bucket=twin-terraform-state-$awsAccountId" `
  -backend-config="key=$Environment/terraform.tfstate" `
  -backend-config="region=$awsRegion" `
  -backend-config="dynamodb_table=twin-terraform-locks" `
  -backend-config="encrypt=true"
Assert-Success "terraform init"

if (-not (terraform workspace list | Select-String $Environment)) {
    terraform workspace new $Environment
} else {
    terraform workspace select $Environment
}
Assert-Success "terraform workspace"

if ($Environment -eq "prod") {
    terraform apply -var-file="prod.tfvars" -var="project_name=$ProjectName" -var="environment=$Environment" -auto-approve
} else {
    terraform apply -var="project_name=$ProjectName" -var="environment=$Environment" -auto-approve
}
Assert-Success "terraform apply"

$ApiUrl        = terraform output -raw api_gateway_url
Assert-Success "terraform output api_gateway_url"
$FrontendBucket = terraform output -raw s3_frontend_bucket
Assert-Success "terraform output s3_frontend_bucket"
$CustomUrl = terraform output -raw custom_domain_url 2>$null
if ($LASTEXITCODE -ne 0) { $CustomUrl = "" }

# 3. Build + deploy frontend
Set-Location ..\frontend

# Create production environment file with API URL.
# Written without a BOM: PowerShell 5.1's "Out-File -Encoding utf8" adds one,
# which corrupts the variable name so Next.js ignores it.
Write-Host "Setting API URL for production..." -ForegroundColor Yellow
[System.IO.File]::WriteAllText((Join-Path (Get-Location) ".env.production"), "NEXT_PUBLIC_API_URL=$ApiUrl`n")

npm install
Assert-Success "npm install"
npm run build
Assert-Success "npm run build"
aws s3 sync .\out "s3://$FrontendBucket/" --delete
Assert-Success "S3 upload"
Set-Location ..

# 4. Final summary
$CfUrl = terraform -chdir=terraform output -raw cloudfront_url
Write-Host "Deployment complete!" -ForegroundColor Green
Write-Host "CloudFront URL : $CfUrl" -ForegroundColor Cyan
if ($CustomUrl) {
    Write-Host "Custom domain  : $CustomUrl" -ForegroundColor Cyan
}
Write-Host "API Gateway    : $ApiUrl" -ForegroundColor Cyan
