# Static Site on AWS with Terraform

Deploy static websites to AWS using S3 + CloudFront + ACM (SSL) with a reusable Terraform module.

## Architecture

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│   User      │────▶│ CloudFront  │────▶│   S3 Bucket │
│ (HTTPS)     │     │ (CDN + SSL) │     │ (Private)   │
└─────────────┘     └─────────────┘     └─────────────┘
                           │
                    ┌──────┴──────┐
                    │ ACM Cert    │
                    │ (SSL/TLS)   │
                    └─────────────┘
```

## Features

- **Private S3 bucket** - No public access, only CloudFront via OAC
- **CloudFront CDN** - Global edge locations, HTTPS redirect, compression
- **ACM SSL Certificate** - Free managed certificates with DNS validation
- **Custom domain** - Automatic CNAME configuration
- **Reusable module** - Deploy multiple sites with different domains

## Prerequisites

1. **AWS Account** with permissions (see IAM Policy below)
2. **Terraform** >= 1.0
3. **Domain** registered at a DNS provider (Cloudflare, Route53, GoDaddy, etc.)
4. **Static files** (index.html, etc.) in a local directory

## Quick Start

### 1. Clone and configure

```bash
# Copy example
cp -r examples/surgefront my-site
cd my-site

# Edit domain
echo 'domain_name = "your-domain.com"' > terraform.tfvars
```

### 2. Add your static files

```bash
# Place your index.html and assets in the example directory
ls -la
# index.html  style.css  images/  terraform.tfvars  main.tf
```

### 3. Deploy

```bash
terraform init
terraform plan
terraform apply
```

### 4. Validate SSL Certificate

After `terraform apply` starts, it will output `acm_validation_records`. Add these **CNAME records** at your DNS provider:

```
Name: _abc123.your-domain.com
Type: CNAME
Value: _xyz789.acm-validations.aws.
```

Wait 2-5 minutes for validation. Terraform will complete automatically.

### 5. Point your domain

Add a **CNAME record** at your DNS provider:

```
Name: www (or @ for apex)
Type: CNAME
Value: d123456.cloudfront.net  (from cloudfront_domain output)
```

### 6. Verify

```bash
curl -I https://your-domain.com
# HTTP/2 200
```

## Module Usage

```hcl
module "static_site" {
  source      = "./modules/static-site"
  domain_name = "example.com"
  aws_region  = "us-east-1"
  content_dir = "./public"
  
  tags = {
    Project = "MyProject"
  }
}
```

### Module Variables

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `domain_name` | Yes | - | Domain for the website |
| `aws_region` | No | `us-east-1` | AWS region |
| `content_dir` | No | `.` | Local directory with static files |
| `index_document` | No | `index.html` | Default index file |
| `error_document` | No | `index.html` | Error page |
| `price_class` | No | `PriceClass_All` | CloudFront price class |
| `tags` | No | `{}` | Tags for all resources |

### Module Outputs

| Output | Description |
|--------|-------------|
| `website_url` | Full HTTPS URL |
| `cloudfront_domain` | CloudFront domain (for CNAME) |
| `cloudfront_distribution_id` | Distribution ID |
| `s3_bucket_name` | S3 bucket name |
| `acm_certificate_arn` | ACM certificate ARN |
| `acm_validation_records` | DNS records for SSL validation |

## IAM Permissions

Attach this policy to your deployment user/role:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "S3FullAccess",
      "Effect": "Allow",
      "Action": [
        "s3:*"
      ],
      "Resource": [
        "arn:aws:s3:::*"
      ]
    },
    {
      "Sid": "CloudFrontFullAccess",
      "Effect": "Allow",
      "Action": [
        "cloudfront:*"
      ],
      "Resource": "*"
    },
    {
      "Sid": "ACMFullAccess",
      "Effect": "Allow",
      "Action": [
        "acm:*"
      ],
      "Resource": "*"
    },
    {
      "Sid": "Route53ReadOnly",
      "Effect": "Allow",
      "Action": [
        "route53:ListHostedZones",
        "route53:GetHostedZone"
      ],
      "Resource": "*"
    },
    {
      "Sid": "IAMReadOnly",
      "Effect": "Allow",
      "Action": [
        "iam:GetUser",
        "iam:ListUsers"
      ],
      "Resource": "*"
    }
  ]
}
```

### AWS Console Setup

1. Go to **IAM** → **Users** → Select user
2. **Add permissions** → **Attach policies directly**
3. Create policy with JSON above → Name: `StaticSiteDeployPolicy`
4. Attach to user

Or use AWS managed policies (less secure):
- `AmazonS3FullAccess`
- `CloudFrontFullAccess`
- `AWSCertificateManagerFullAccess`

## Deploying Multiple Sites

Each site needs its own Terraform configuration:

```bash
# Site 1
mkdir site-a
cd site-a
cat > main.tf <<'EOF'
module "site" {
  source      = "../modules/static-site"
  domain_name = "site-a.example.com"
}
EOF
terraform init && terraform apply

# Site 2
mkdir site-b
cd site-b
cat > main.tf <<'EOF'
module "site" {
  source      = "../modules/static-site"
  domain_name = "site-b.example.com"
}
EOF
terraform init && terraform apply
```

## DNS Providers

| Provider | CNAME Setup | Notes |
|----------|-------------|-------|
| **Cloudflare** | DNS → Add Record → CNAME | Proxy status: DNS Only (gray cloud) |
| **Route53** | Create Record → CNAME | Or use Alias if in same account |
| **GoDaddy** | DNS → Add → CNAME | |
| **Namecheap** | Advanced DNS → Add Record → CNAME | |
| **Vercel/Netlify** | Not needed | Use their DNS instead |

## Troubleshooting

### 403 Forbidden
- Check S3 bucket policy allows CloudFront OAC
- Verify OAC is attached to distribution origin
- Ensure `aws_s3_bucket_public_access_block` blocks public access

### Certificate Stuck in PENDING_VALIDATION
- Add validation CNAME records at DNS provider
- Wait up to 30 minutes for DNS propagation
- Check `aws acm describe-certificate --certificate-arn <arn>`

### CloudFront Not Updated
- Invalidation: `aws cloudfront create-invalidation --distribution-id <id> --paths "/*"`
- Wait 5-15 minutes for edge propagation

### Custom Domain 403
- Ensure domain is in `aliases` in CloudFront distribution
- Verify ACM certificate is validated and attached
- Check `viewer_certificate` uses `acm_certificate_arn`

## Cleanup

```bash
terraform destroy
```

This removes:
- CloudFront distribution
- ACM certificate
- S3 bucket and objects
- OAC

## Cost Estimate (us-east-1)

| Service | Monthly Cost |
|---------|--------------|
| S3 Storage (1GB) | $0.023 |
| S3 Requests (10K) | $0.0004 |
| CloudFront (100GB) | $8.50 |
| ACM Certificate | Free |
| **Total** | **~$8.50/month** |

## Security

- S3 bucket is **private** - only accessible via CloudFront OAC
- HTTPS enforced - HTTP redirects to HTTPS
- TLS 1.2+ only
- Security headers via CloudFront (add custom headers if needed)

## License

MIT