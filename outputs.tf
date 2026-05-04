output "bucket_name" {
  description = "S3 bucket name for product images"
  value       = aws_s3_bucket.bucket.bucket
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.bucket.arn
}

output "cloudfront_domain" {
  description = "CloudFront distribution domain name"
  value       = aws_cloudfront_distribution.cdn.domain_name
}

output "cloudfront_https_url" {
  description = "HTTPS URL to serve content via CloudFront"
  value       = "https://${aws_cloudfront_distribution.cdn.domain_name}"
}

output "cloudfront_distribution_id" {
  description = "CloudFront distribution ID (useful for cache invalidations)"
  value       = aws_cloudfront_distribution.cdn.id
}

output "malware_scanner_function_name" {
  description = "Lambda function name for malware scanning"
  value       = aws_lambda_function.malware_scanner.function_name
}

output "image_transformer_function_name" {
  description = "Lambda function name for image transformations"
  value       = aws_lambda_function.image_transformer.function_name
}

output "inventory_bucket_name" {
  description = "S3 inventory report bucket"
  value       = aws_s3_bucket.inventory_bucket.bucket
}