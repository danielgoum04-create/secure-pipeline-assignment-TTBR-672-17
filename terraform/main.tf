resource "aws_s3_bucket" "assignment_bucket" {
  bucket = "ttbr-672-17-security-demo-bucket"
}

# Block all public access
resource "aws_s3_bucket_public_access_block" "assignment_bucket_access" {
  bucket = aws_s3_bucket.assignment_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Get the current AWS account identity
data "aws_caller_identity" "current" {}

# Create a KMS key with an explicit security policy
resource "aws_kms_key" "assignment_bucket_key" {
  description         = "KMS key for assignment S3 bucket"
  enable_key_rotation = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnableAccountAdministration"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })
}

# Encrypt the bucket using AWS KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "assignment_bucket_encryption" {
  bucket = aws_s3_bucket.assignment_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.assignment_bucket_key.arn
    }

    bucket_key_enabled = true
  }
}

# Enable bucket versioning
resource "aws_s3_bucket_versioning" "assignment_bucket_versioning" {
  bucket = aws_s3_bucket.assignment_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Manage incomplete multipart uploads
resource "aws_s3_bucket_lifecycle_configuration" "assignment_bucket_lifecycle" {
  bucket = aws_s3_bucket.assignment_bucket.id

  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
