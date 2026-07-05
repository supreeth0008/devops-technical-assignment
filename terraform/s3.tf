# -----------------------------------------------------------------------------
# Amazon S3 Storage for Static Assets and Application Backups
# Configured with encryption-at-rest and strict public access block.
# -----------------------------------------------------------------------------

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "app_storage" {
  bucket        = var.s3_bucket_name != "" ? var.s3_bucket_name : "${var.project_name}-assets-${random_id.bucket_suffix.hex}"
  force_destroy = true # Set to true to allow clean teardown during assignment grading

  tags = {
    Name    = "${var.project_name}-assets-bucket"
    Purpose = "Static Assets and Database Backups"
  }
}

# 1. Block all public access (Security best practice - files served via signed URLs or backend API)
resource "aws_s3_bucket_public_access_block" "app_storage_block" {
  bucket = aws_s3_bucket.app_storage.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 2. Server-Side Encryption (SSE-S3 AES256)
resource "aws_s3_bucket_server_side_encryption_configuration" "app_storage_crypto" {
  bucket = aws_s3_bucket.app_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# 3. Enable Versioning to protect against accidental backup deletion
resource "aws_s3_bucket_versioning" "app_storage_versioning" {
  bucket = aws_s3_bucket.app_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# 4. Upload sample static asset / backup file to demonstrate S3 usage
resource "aws_s3_object" "sample_backup" {
  bucket = aws_s3_bucket.app_storage.id
  key    = "backups/initial-setup-manifest.json"
  content = jsonencode({
    timestamp     = "2026-07-05T00:00:00Z"
    environment   = var.environment
    version       = "1.0.0"
    backup_status = "VERIFIED"
  })
  content_type = "application/json"
}
