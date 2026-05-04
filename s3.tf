# ─────────────────────────────────────────────
# S3 Bucket – Private Product Image Storage
# ─────────────────────────────────────────────

resource "aws_s3_bucket" "bucket" {
  bucket = var.bucket_name

  tags = {
    Name        = var.bucket_name
    Environment = "production"
    Purpose     = "product-images"
  }
}

# ── Enforce bucket-owner-only access ──────────
resource "aws_s3_bucket_ownership_controls" "ownership" {
  bucket = aws_s3_bucket.bucket.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# ── Block ALL public access ────────────────────
resource "aws_s3_bucket_public_access_block" "block" {
  bucket = aws_s3_bucket.bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  depends_on = [aws_s3_bucket_ownership_controls.ownership]
}

# ── Versioning (required for lifecycle) ────────
resource "aws_s3_bucket_versioning" "versioning" {
  bucket = aws_s3_bucket.bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# ── AES-256 Server-Side Encryption ────────────
resource "aws_s3_bucket_server_side_encryption_configuration" "encryption" {
  bucket = aws_s3_bucket.bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# ── Bucket Policy – CloudFront OAC only ────────
resource "aws_s3_bucket_policy" "cloudfront_policy" {
  bucket = aws_s3_bucket.bucket.id

  # Must run AFTER public-access block is in place
  depends_on = [aws_s3_bucket_public_access_block.block]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontOACOnly"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.bucket.arn}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.cdn.arn
          }
        }
      },
      # Allow Lambda (malware scanner) to read/tag uploaded objects
      {
        Sid    = "AllowLambdaMalwareScanner"
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_role.lambda_role.arn
        }
        Action = [
          "s3:GetObject",
          "s3:PutObjectTagging",
          "s3:DeleteObject"
        ]
        Resource = "${aws_s3_bucket.bucket.arn}/*"
      }
    ]
  })
}

# ── Lifecycle – Intelligent-Tiering → Glacier ──
resource "aws_s3_bucket_lifecycle_configuration" "lifecycle" {
  bucket = aws_s3_bucket.bucket.id

  # Lifecycle needs versioning to be set first
  depends_on = [aws_s3_bucket_versioning.versioning]

  rule {
    id     = "intelligent-tiering-then-glacier"
    status = "Enabled"

    # Current versions
    transition {
      days          = 30
      storage_class = "INTELLIGENT_TIERING"
    }

    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    transition {
      days          = 365
      storage_class = "DEEP_ARCHIVE"
    }

    # Non-current (old) versions
    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# ── S3 Inventory ───────────────────────────────
resource "aws_s3_bucket" "inventory_bucket" {
  bucket = "${var.bucket_name}-inventory"

  tags = {
    Name    = "${var.bucket_name}-inventory"
    Purpose = "s3-inventory-reports"
  }
}

resource "aws_s3_bucket_public_access_block" "inventory_block" {
  bucket = aws_s3_bucket.inventory_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "inventory_policy" {
  bucket = aws_s3_bucket.inventory_bucket.id

  depends_on = [aws_s3_bucket_public_access_block.inventory_block]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "AllowS3InventoryWrite"
      Effect = "Allow"
      Principal = {
        Service = "s3.amazonaws.com"
      }
      Action   = "s3:PutObject"
      Resource = "${aws_s3_bucket.inventory_bucket.arn}/inventory/*"
      Condition = {
        StringEquals = {
          "s3:x-amz-acl"    = "bucket-owner-full-control"
          "AWS:SourceBucket" = aws_s3_bucket.bucket.id
        }
      }
    }]
  })
}

resource "aws_s3_bucket_inventory" "inventory" {
  bucket = aws_s3_bucket.bucket.id
  name   = "weekly-full-inventory"

  included_object_versions = "All"

  schedule {
    frequency = "Weekly"
  }

  destination {
    bucket {
      format     = "CSV"
      bucket_arn = aws_s3_bucket.inventory_bucket.arn
      prefix     = "inventory"
    }
  }

  optional_fields = [
    "Size",
    "LastModifiedDate",
    "StorageClass",
    "ETag",
    "EncryptionStatus",
  ]
}

# ── S3 Event Notification → Lambda (malware) ───
resource "aws_s3_bucket_notification" "malware_scan_trigger" {
  bucket = aws_s3_bucket.bucket.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.malware_scanner.arn
    events              = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_lambda_permission.allow_s3]
}
