output "bucket_name" {
  description = "S3 bucket used by the dev Terraform backend."
  value       = aws_s3_bucket.state.bucket
}
