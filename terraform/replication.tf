# ==========================================================
# CROSS-REGION REPLICATION - DESTINATION BUCKETS
# Secondary region: us-west-2
# ==========================================================

# Backup for the main assignment bucket
resource "aws_s3_bucket" "replica_assignment_bucket" {
  provider = aws.replica
  bucket   = "ttbr-672-17-security-demo-replica"

  # This bucket is a replication destination, not a source.
  #checkov:skip=CKV_AWS_144:Destination-only replication bucket
}

# Backup for the access logging bucket
resource "aws_s3_bucket" "replica_logging_bucket" {
  provider = aws.replica
  bucket   = "ttbr-672-17-security-demo-logs-replica"

  # This bucket is a replication destination, not a source.
  #checkov:skip=CKV_AWS_144:Destination-only replication bucket

  # This bucket receives server access logs and must use SSE-S3.
  #checkov:skip=CKV_AWS_145:Access log destination requires SSE-S3
  #checkov:skip=CKV_AWS_18:Logging destination must not log itself
}

# Block public access on both replica buckets
resource "aws_s3_bucket_public_access_block" "replica_assignment_access" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_assignment_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_public_access_block" "replica_logging_access" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning on both replica buckets
resource "aws_s3_bucket_versioning" "replica_assignment_versioning" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_assignment_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_versioning" "replica_logging_versioning" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_logging_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Create a KMS key in the secondary region
resource "aws_kms_key" "replica_key" {
  provider = aws.replica

  description         = "KMS key for cross-region S3 replicas"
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

# Encrypt the replica assignment bucket with KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "replica_assignment_encryption" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_assignment_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.replica_key.arn
    }

    bucket_key_enabled = true
  }
}

# The replica logging bucket uses SSE-S3
# because it receives server access logs.
resource "aws_s3_bucket_server_side_encryption_configuration" "replica_logging_encryption" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Lifecycle management for both replica buckets
resource "aws_s3_bucket_lifecycle_configuration" "replica_assignment_lifecycle" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_assignment_bucket.id

  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "replica_logging_lifecycle" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_logging_bucket.id

  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# ==========================================================
# ACCESS LOGGING FOR THE REPLICA ASSIGNMENT BUCKET
# ==========================================================

resource "aws_s3_bucket_policy" "replica_logging_policy" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_logging_bucket.id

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
        Resource = "${aws_s3_bucket.replica_logging_bucket.arn}/*"
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.replica_assignment_bucket.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

resource "aws_s3_bucket_logging" "replica_assignment_logging" {
  provider = aws.replica

  bucket        = aws_s3_bucket.replica_assignment_bucket.id
  target_bucket = aws_s3_bucket.replica_logging_bucket.id
  target_prefix = "replica-access-logs/"
}

# ==========================================================
# IAM ROLE FOR S3 REPLICATION
# ==========================================================

resource "aws_iam_role" "s3_replication_role" {
  name = "ttbr-672-17-s3-replication-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy" "s3_replication_policy" {
  name = "ttbr-672-17-s3-replication-policy"
  role = aws_iam_role.s3_replication_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadSourceBuckets"
        Effect = "Allow"
        Action = [
          "s3:GetReplicationConfiguration",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.assignment_bucket.arn,
          aws_s3_bucket.logging_bucket.arn
        ]
      },
      {
        Sid    = "ReadSourceObjects"
        Effect = "Allow"
        Action = [
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionTagging"
        ]
        Resource = [
          "${aws_s3_bucket.assignment_bucket.arn}/*",
          "${aws_s3_bucket.logging_bucket.arn}/*"
        ]
      },
      {
        Sid    = "WriteReplicaObjects"
        Effect = "Allow"
        Action = [
          "s3:ReplicateObject",
          "s3:ReplicateDelete",
          "s3:ReplicateTags"
        ]
        Resource = [
          "${aws_s3_bucket.replica_assignment_bucket.arn}/*",
          "${aws_s3_bucket.replica_logging_bucket.arn}/*"
        ]
      },
      {
        Sid    = "UseEncryptionKeys"
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:Encrypt",
          "kms:GenerateDataKey",
          "kms:DescribeKey"
        ]
        Resource = [
          aws_kms_key.assignment_bucket_key.arn,
          aws_kms_key.replica_key.arn
        ]
      }
    ]
  })
}

# ==========================================================
# REPLICATION CONFIGURATION
# ==========================================================

# Replicate the main assignment bucket
resource "aws_s3_bucket_replication_configuration" "assignment_replication" {
  bucket = aws_s3_bucket.assignment_bucket.id
  role   = aws_iam_role.s3_replication_role.arn

  rule {
    id     = "assignment-bucket-cross-region-replication"
    status = "Enabled"

    priority = 1

    filter {}

    source_selection_criteria {
      sse_kms_encrypted_objects {
        status = "Enabled"
      }
    }

    destination {
      bucket = aws_s3_bucket.replica_assignment_bucket.arn

      encryption_configuration {
        replica_kms_key_id = aws_kms_key.replica_key.arn
      }
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.assignment_bucket_versioning,
    aws_s3_bucket_versioning.replica_assignment_versioning,
    aws_iam_role_policy.s3_replication_policy
  ]
}

# Replicate the access logging bucket
resource "aws_s3_bucket_replication_configuration" "logging_replication" {
  bucket = aws_s3_bucket.logging_bucket.id
  role   = aws_iam_role.s3_replication_role.arn

  rule {
    id     = "logging-bucket-cross-region-replication"
    status = "Enabled"

    priority = 1

    filter {}

    destination {
      bucket = aws_s3_bucket.replica_logging_bucket.arn
    }
  }

  depends_on = [
    aws_s3_bucket_versioning.logging_bucket_versioning,
    aws_s3_bucket_versioning.replica_logging_versioning,
    aws_iam_role_policy.s3_replication_policy
  ]
}
