# ─────────────────────────────────────────────
# Lambda – Malware Scanner (triggered on S3 upload)
# ─────────────────────────────────────────────

resource "aws_lambda_function" "malware_scanner" {
  function_name = var.lambda_function_name
  role          = aws_iam_role.lambda_role.arn
  handler       = "index.handler"
  runtime       = "python3.11"
  timeout       = 60
  memory_size   = 512

  filename         = "lambda.zip"
  source_code_hash = filebase64sha256("lambda.zip")

  environment {
    variables = {
      BUCKET_NAME = var.bucket_name
    }
  }

  tags = {
    Purpose = "malware-scanning"
  }
}

# ── Allow S3 to invoke Lambda ──────────────────
resource "aws_lambda_permission" "allow_s3" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.malware_scanner.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.bucket.arn
}

# ─────────────────────────────────────────────
# (OPTIONAL) Lambda – Image Transformer
# ─────────────────────────────────────────────

resource "aws_lambda_function" "image_transformer" {
  function_name = "${var.lambda_function_name}_image_transformer"
  role          = aws_iam_role.lambda_role.arn
  handler       = "index.handler"
  runtime       = "python3.11"
  timeout       = 30
  memory_size   = 256

  filename         = "lambda.zip"
  source_code_hash = filebase64sha256("lambda.zip")

  environment {
    variables = {
      BUCKET_NAME = var.bucket_name
    }
  }

  tags = {
    Purpose = "image-transformation"
  }
}

# ── S3 Access Point (OPTIONAL, safe to keep) ──
resource "aws_s3_access_point" "image_ap" {
  bucket = aws_s3_bucket.bucket.id
  name   = "${var.bucket_name}-image-ap"

  public_access_block_configuration {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}