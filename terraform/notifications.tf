# ==========================================================
# S3 EVENT NOTIFICATIONS - PRIMARY REGION
# ==========================================================

resource "aws_sqs_queue" "primary_s3_events" {
  name                    = "ttbr-672-17-primary-s3-events"
  sqs_managed_sse_enabled = true
}

# Allow the two primary S3 buckets to send events to SQS
resource "aws_sqs_queue_policy" "primary_s3_events_policy" {
  queue_url = aws_sqs_queue.primary_s3_events.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowAssignmentBucketEvents"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action   = "sqs:SendMessage"
        Resource = aws_sqs_queue.primary_s3_events.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_s3_bucket.assignment_bucket.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AllowLoggingBucketEvents"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action   = "sqs:SendMessage"
        Resource = aws_sqs_queue.primary_s3_events.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_s3_bucket.logging_bucket.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# Monitor object creation in the assignment bucket
resource "aws_s3_bucket_notification" "assignment_events" {
  bucket = aws_s3_bucket.assignment_bucket.id

  queue {
    queue_arn = aws_sqs_queue.primary_s3_events.arn
    events    = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_sqs_queue_policy.primary_s3_events_policy]
}

# Monitor object creation in the logging bucket
resource "aws_s3_bucket_notification" "logging_events" {
  bucket = aws_s3_bucket.logging_bucket.id

  queue {
    queue_arn = aws_sqs_queue.primary_s3_events.arn
    events    = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_sqs_queue_policy.primary_s3_events_policy]
}

# ==========================================================
# S3 EVENT NOTIFICATIONS - REPLICA REGION
# ==========================================================

resource "aws_sqs_queue" "replica_s3_events" {
  provider                = aws.replica
  name                    = "ttbr-672-17-replica-s3-events"
  sqs_managed_sse_enabled = true
}

# Allow the two replica S3 buckets to send events to SQS
resource "aws_sqs_queue_policy" "replica_s3_events_policy" {
  provider  = aws.replica
  queue_url = aws_sqs_queue.replica_s3_events.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowAssignmentReplicaEvents"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action   = "sqs:SendMessage"
        Resource = aws_sqs_queue.replica_s3_events.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_s3_bucket.replica_assignment_bucket.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      {
        Sid    = "AllowLoggingReplicaEvents"
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action   = "sqs:SendMessage"
        Resource = aws_sqs_queue.replica_s3_events.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_s3_bucket.replica_logging_bucket.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# Monitor object creation in the assignment replica
resource "aws_s3_bucket_notification" "replica_assignment_events" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_assignment_bucket.id

  queue {
    queue_arn = aws_sqs_queue.replica_s3_events.arn
    events    = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_sqs_queue_policy.replica_s3_events_policy]
}

# Monitor object creation in the logging replica
resource "aws_s3_bucket_notification" "replica_logging_events" {
  provider = aws.replica
  bucket   = aws_s3_bucket.replica_logging_bucket.id

  queue {
    queue_arn = aws_sqs_queue.replica_s3_events.arn
    events    = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_sqs_queue_policy.replica_s3_events_policy]
}
