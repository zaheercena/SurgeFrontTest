#!/bin/bash
# Deploy script for static site module
# Usage: ./deploy.sh <domain_name> [aws_region]

set -e

DOMAIN="${1:-}"
REGION="${2:-us-east-1}"

if [[ -z "$DOMAIN" ]]; then
  echo "Usage: $0 <domain_name> [aws_region]"
  echo "Example: $0 example.com us-east-1"
  exit 1
fi

DIR="examples/${DOMAIN//./-}"

echo "Creating deployment for $DOMAIN in $REGION..."

mkdir -p "$DIR"

cat > "$DIR/main.tf" <<EOF
terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  type    = string
  default = "$REGION"
}

variable "domain_name" {
  type    = string
  default = "$DOMAIN"
}

module "static_site" {
  source      = "../../modules/static-site"
  domain_name = var.domain_name
  aws_region  = var.aws_region
  content_dir = "."
  
  tags = {
    Project     = "StaticSite"
    Domain      = var.domain_name
    ManagedBy   = "Terraform"
  }
}

output "website_url" {
  value = module.static_site.website_url
}

output "cloudfront_domain" {
  value = module.static_site.cloudfront_domain
}

output "acm_validation_records" {
  value = module.static_site.acm_validation_records
}
EOF

cat > "$DIR/terraform.tfvars" <<EOF
aws_region  = "$REGION"
domain_name = "$DOMAIN"
EOF

echo "Created $DIR/"
echo ""
echo "Next steps:"
echo "  1. Add your static files (index.html, etc.) to $DIR/"
echo "  2. cd $DIR && terraform init"
echo "  3. terraform plan"
echo "  4. terraform apply"
echo "  5. Add ACM validation CNAME records at your DNS provider"
echo "  6. Add CNAME record pointing to CloudFront domain"