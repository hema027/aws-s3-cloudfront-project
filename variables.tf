variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "eu-north-1"
}

variable "bucket_name" {
  description = "S3 bucket name for product images"
  type        = string
  default     = "hema-evershop-2026"
}

variable "lambda_function_name" {
  description = "Lambda function name for malware scanning"
  type        = string
  default     = "s3_malware_scanner"
}
