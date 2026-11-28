output "bucket_id" {
  description = "ID-n'ny bucket S3"
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "ARN-n'ny bucket S3"
  value       = aws_s3_bucket.this.arn
}
