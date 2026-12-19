# Separate S3 bucket for access logs
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "ttbr-672-17-security-demo-logs"

  # Checkov exception: AWS S3 server access log destination
  # buckets require SSE-S3 (AES256), not SSE-KMS.
  #checkov:skip=CKV_AWS_145:AWS server access log destination requires SSE-S3
}

# Block all public access to the logging bucket
resource "aws_s3_bucket_public_access_block" "logging_bucket_access" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable AES256 encryption for the logging bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_encryption" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Allow the S3 logging service to deliver access logs
resource "aws_s3_bucket_policy" "logging_bucket_policy" {
  bucket = aws_s3_bucket.logging_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowS3LogDelivery"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.logging_bucket.arn}/*"
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.assignment_bucket.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# Enable access logging on the main assignment bucket
resource "aws_s3_bucket_logging" "assignment_bucket_logging" {
  bucket        = aws_s3_bucket.assignment_bucket.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "access-logs/"
}

# Enable versioning for the logging bucket
resource "aws_s3_bucket_versioning" "logging_bucket_versioning" {
  bucket = aws_s3_bucket.logging_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Add lifecycle management to the logging bucket
resource "aws_s3_bucket_lifecycle_configuration" "logging_bucket_lifecycle" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
