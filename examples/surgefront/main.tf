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
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"
}

variable "domain_name" {
  description = "Domain name for the website"
  type        = string
  default     = "surgefront.cozmot.com"
}

module "static_site" {
  source      = "../../modules/static-site"
  domain_name = var.domain_name
  aws_region  = var.aws_region
  content_dir = "."
  
  tags = {
    Project     = "SurgeFrontTest"
    Environment = "production"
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