# AWS Advanced S3 Storage for Product Images

[![Terraform](https://img.shields.io/badge/Terraform-5.x-7B42BC?logo=terraform)](https://terraform.io)
[![AWS](https://img.shields.io/badge/AWS-eu--north--1-FF9900?logo=amazonaws)](https://aws.amazon.com)
[![License](https://img.shields.io/badge/License-MIT-green)](LICENSE)

A production-grade AWS infrastructure for serving and managing product images using a private S3 bucket, CloudFront CDN, Lambda-based malware scanning, and S3 Object Lambda for on-demand image transformations — all provisioned with Terraform.

---
<p align="center">
  <img src="aws_s3_cloudfront_architecture (1).svg" alt="AWS S3 + CloudFront + Lambda Architecture" width="800"/>
</p>


DRIVE LINK:

https://docs.google.com/document/d/1031e4yItQNn08D5csQlfwvHo-yip6tZM/edit?usp=sharing&ouid=106820311368980724715&rtpof=true&sd=true

## Architecture

```
User (Browser)
     │ HTTPS
     ▼
┌──────────────────────────┐
│  CloudFront Distribution │  ← OAC (Origin Access Control)
│  dw4u6eb4mn6vj.cf.net    │    PriceClass_100, HTTPS only
│  + /thumbnails/* behavior│    AWS managed cache policies
└────────────┬─────────────┘
             │ sigv4 (OAC)
             ▼
┌────────────────────────────────────────────┐   ◄── eu-north-1
│         S3 Bucket: hema-evershop-2026      │
│                                            │
│  • BucketOwnerEnforced (no public ACLs)    │
│  • AES-256 server-side encryption          │
│  • Versioning enabled                      │
│  • Lifecycle: 30d → Intelligent-Tiering    │
│              90d → Glacier                 │
│             365d → Deep Archive            │
│  • S3 Inventory → separate inventory bucket│
│  • Pre-signed URL support                  │
└───────────────┬────────────────────────────┘
                │ s3:ObjectCreated:*
                ▼
┌─────────────────────────────────────────────┐
│  Lambda: s3_malware_scanner (Python 3.11)   │
│                                             │
│  1. Reads uploaded object                   │
│  2. Scans for EICAR / malware signatures    │
│  3. Tags object → CLEAN or INFECTED         │
│  4. Deletes INFECTED objects immediately    │
└─────────────────────────────────────────────┘
                │ s3:GetObject (via Object Lambda)
                ▼
┌─────────────────────────────────────────────┐
│  Lambda: image_transformer (Python 3.11)    │
│  S3 Object Lambda Access Point              │
│                                             │
│  On-demand image transformations:           │
│  thumbnails, resize, watermark              │
└─────────────────────────────────────────────┘
```

---

## Features

| Feature | Implementation |
|---|---|
| **Private S3 bucket** | `BucketOwnerEnforced`, all public access blocked |
| **Encryption** | AES-256 SSE with bucket key enabled |
| **CloudFront CDN** | OAC (v4 signing), HTTPS redirect, security headers |
| **Pre-signed URLs** | Supported via IAM role & bucket policy |
| **S3 Object Lambda** | On-demand image transformations (thumbnails) |
| **Lifecycle rules** | Intelligent-Tiering → Glacier → Deep Archive |
| **S3 Inventory** | Weekly CSV reports to dedicated inventory bucket |
| **Malware scanning** | Lambda triggered on every upload, tags & deletes threats |
| **IaC** | 100% Terraform (AWS provider ~5.0) |

---

## Project Structure

```
.
├── main.tf              # Provider & Terraform config
├── variables.tf         # Input variables
├── terraform.tfvars     # Variable values (region, bucket name)
├── s3.tf                # S3 bucket, policies, lifecycle, inventory, notifications
├── iam.tf               # Lambda IAM role & policies
├── lambda.tf            # Lambda functions + S3 Object Lambda access point
├── cloudfront.tf        # CloudFront distribution with OAC
├── outputs.tf           # Output values
├── index.py             # Lambda handler (malware scanner)
├── lambda.zip           # Packaged Lambda deployment artifact
└── .gitignore           # Excludes .terraform/, *.tfstate, *.zip
```

---

## Prerequisites

| Tool | Version | Install |
|---|---|---|
| Terraform | >= 1.3.0 | [terraform.io/downloads](https://developer.hashicorp.com/terraform/downloads) |
| AWS CLI | v2 | [aws.amazon.com/cli](https://aws.amazon.com/cli/) |
| Python | 3.11+ | [python.org](https://python.org) (for Lambda development) |
| AWS Account | — | With IAM permissions for S3, Lambda, CloudFront, IAM |

---

## Quick Start

### 1. Configure AWS credentials

```bash
aws configure
# AWS Access Key ID: <your-key>
# AWS Secret Access Key: <your-secret>
# Default region: eu-north-1
# Default output format: json
```

### 2. Package the Lambda function

```bash
zip lambda.zip index.py
```

### 3. Initialize Terraform

```bash
terraform init
```

### 4. Preview the plan

```bash
terraform plan
```

### 5. Deploy

```bash
terraform apply
```

Type `yes` when prompted. CloudFront provisioning takes ~3 minutes.

### 6. Upload content

```bash
aws s3 cp index.html s3://hema-evershop-2026/
```

### 7. Invalidate CloudFront cache

```powershell
# PowerShell (single line)
aws cloudfront create-invalidation --distribution-id E2XX1YT3DHVCPW --paths "/*"
```

```bash
# Bash / macOS / Linux
aws cloudfront create-invalidation \
  --distribution-id E2XX1YT3DHVCPW \
  --paths "/*"
```

---

## Configuration

Edit `terraform.tfvars` to customise:

```hcl
aws_region           = "eu-north-1"
bucket_name          = "hema-evershop-2026"
lambda_function_name = "s3_malware_scanner"
```

---

## Outputs

After `terraform apply` the following values are printed:

| Output | Description |
|---|---|
| `bucket_name` | S3 bucket name |
| `bucket_arn` | S3 bucket ARN |
| `cloudfront_domain` | CloudFront domain (e.g. `dw4u6eb4mn6vj.cloudfront.net`) |
| `cloudfront_https_url` | Full HTTPS URL for content delivery |
| `cloudfront_distribution_id` | Distribution ID (for cache invalidations) |
| `malware_scanner_function_name` | Lambda scanner function name |
| `image_transformer_function_name` | Lambda transformer function name |
| `inventory_bucket_name` | S3 inventory report bucket name |

---

## How the Malware Scanner Works

Every file uploaded to S3 triggers the `s3_malware_scanner` Lambda automatically:

```
Upload to S3
     │
     ▼
Lambda reads object body
     │
     ├─ CLEAN?  → Tag object  { malware-scan: CLEAN }
     │
     └─ INFECTED? → Tag object { malware-scan: INFECTED }
                  → Delete object immediately
```

The scanner checks for the EICAR test string by default. Replace the detection logic in `index.py` with a real antivirus SDK (e.g. ClamAV layer) for production use.

---

## Lifecycle Policy

Objects automatically move through storage tiers to reduce cost:

```
Day 0     →  STANDARD         (active serving)
Day 30    →  INTELLIGENT_TIERING
Day 90    →  GLACIER           (archival, 3–5hr retrieval)
Day 365   →  DEEP_ARCHIVE      (cheapest, 12hr retrieval)

Old versions expire after 90 days.
```

---

## Security

- All public access is blocked on the S3 bucket
- CloudFront accesses S3 exclusively via OAC (sigv4 signed requests)
- No AWS credentials are stored in code — use `aws configure` or IAM instance roles
- The Lambda role follows least-privilege: only `GetObject`, `PutObjectTagging`, `DeleteObject`, `ListBucket`
- HTTPS is enforced at CloudFront (`redirect-to-https`)
- Security response headers are applied via AWS managed policy

---

## Tear Down

To destroy all AWS resources:

```bash
terraform destroy
```

> **Warning**: This permanently deletes the S3 bucket and all objects inside it.

---

## Known Limitations

- S3 Object Lambda access points require an AWS account that has previously used the service. If your account is new, the `image_transform_ap` resource will return a 403. Remove `aws_s3control_object_lambda_access_point` from `lambda.tf` and `outputs.tf` if not needed.
- CloudFront distributions take 3–15 minutes to fully deploy and propagate globally.
- The lifecycle `rule` block should include a `filter {}` block to silence a provider deprecation warning (currently a warning, not an error).

---

## Live Deployment

| Resource | Value |
|---|---|
| S3 Bucket | `hema-evershop-2026` (eu-north-1) |
| CloudFront URL | https://dw4u6eb4mn6vj.cloudfront.net |
| Distribution ID | `E2XX1YT3DHVCPW` |

---

## License

MIT — free to use and modify.
