resource "aws_s3_bucket" "this" {
  #checkov:skip=CKV_AWS_144:Lab mono-région, la réplication cross-région n'est pas nécessaire
  #checkov:skip=CKV_AWS_18:Lab, pas de bucket de logs dédié (coût et complexité inutiles)
  #checkov:skip=CKV_AWS_145:SSE-S3 (AES256) suffisant pour le lab, KMS ajouterait un coût mensuel
  #checkov:skip=CKV2_AWS_62:Lab, aucune notification d'évènement requise

  bucket = var.bucket_name

  tags = {
    Name        = var.bucket_name
    Environment = var.environment
    ManagedBy   = "OpenTofu"
    Platform    = "GitOps-IaC-Lab"
  }
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "abort-multipart-and-expire-old-versions"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}
