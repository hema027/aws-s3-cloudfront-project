# ─────────────────────────────────────────────
# IAM – Lambda Execution Role
# ─────────────────────────────────────────────

resource "aws_iam_role" "lambda_role" {
  name = "lambda_s3_malware_scanner_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })

  tags = {
    Purpose = "malware-scanning-lambda"
  }
}

# ── Basic Lambda execution (CloudWatch Logs) ──
resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# ── Inline policy: S3 read + tag + delete ─────
resource "aws_iam_role_policy" "lambda_s3_policy" {
  name = "lambda_s3_malware_access"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadAndTagObjects"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObjectTagging",
          "s3:GetObjectTagging",
          "s3:DeleteObject"
        ]
        Resource = "arn:aws:s3:::${var.bucket_name}/*"
      },
      {
        Sid    = "ListBucket"
        Effect = "Allow"
        Action = "s3:ListBucket"
        Resource = "arn:aws:s3:::${var.bucket_name}"
      }
    ]
  })
}
