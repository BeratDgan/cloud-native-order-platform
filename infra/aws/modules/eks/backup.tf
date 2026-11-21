data "aws_caller_identity" "backup" {}

resource "aws_s3_bucket" "orders_backup" {
  bucket = "${var.name}-orders-backups-${data.aws_caller_identity.backup.account_id}"
}

resource "aws_s3_bucket_public_access_block" "orders_backup" {
  bucket                  = aws_s3_bucket.orders_backup.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "orders_backup" {
  bucket = aws_s3_bucket.orders_backup.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "orders_backup" {
  bucket = aws_s3_bucket.orders_backup.id
  rule {
    id     = "expire-lab-backups"
    status = "Enabled"
    filter { prefix = "orders/" }
    expiration { days = 14 }
    abort_incomplete_multipart_upload { days_after_initiation = 1 }
  }
}

data "aws_iam_policy_document" "orders_backup_assume" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/eks-cluster-name"
      values   = [aws_eks_cluster.lab.name]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-namespace"
      values   = ["demo"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-service-account"
      values   = ["orders-backup"]
    }
  }
}

resource "aws_iam_role" "orders_backup" {
  name               = "${var.name}-orders-backup"
  assume_role_policy = data.aws_iam_policy_document.orders_backup_assume.json
}

resource "aws_iam_role_policy" "orders_backup" {
  name = "write-orders-dumps"
  role = aws_iam_role.orders_backup.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:PutObject", "s3:AbortMultipartUpload"]
      Resource = "${aws_s3_bucket.orders_backup.arn}/orders/*"
    }]
  })
}

resource "aws_eks_pod_identity_association" "orders_backup" {
  cluster_name    = aws_eks_cluster.lab.name
  namespace       = "demo"
  service_account = "orders-backup"
  role_arn        = aws_iam_role.orders_backup.arn

  depends_on = [aws_eks_addon.pod_identity_agent, aws_iam_role_policy.orders_backup]
}

output "orders_backup_bucket" {
  value = aws_s3_bucket.orders_backup.id
}
