# Terraform owns the secret's metadata, not its username/password value.
# Populate the value separately so credentials never enter Terraform state.
resource "aws_secretsmanager_secret" "postgresql" {
  name                    = "${var.name}/postgresql"
  description             = "PostgreSQL credentials for the lab; JSON keys: username and password."
  recovery_window_in_days = 7
}

data "aws_iam_policy_document" "external_secrets_assume" {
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
      values   = ["external-secrets"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-service-account"
      values   = ["external-secrets"]
    }
  }
}

resource "aws_iam_role" "external_secrets" {
  name               = "${var.name}-external-secrets"
  assume_role_policy = data.aws_iam_policy_document.external_secrets_assume.json
}

# Read access to this one secret; no write, delete or account-wide listing.
data "aws_iam_policy_document" "external_secrets_read" {
  statement {
    actions = [
      "secretsmanager:GetResourcePolicy",
      "secretsmanager:GetSecretValue",
      "secretsmanager:DescribeSecret",
      "secretsmanager:ListSecretVersionIds",
    ]
    resources = [aws_secretsmanager_secret.postgresql.arn]
  }
}

resource "aws_iam_role_policy" "external_secrets_read" {
  name   = "read-postgresql-credentials"
  role   = aws_iam_role.external_secrets.id
  policy = data.aws_iam_policy_document.external_secrets_read.json
}

# The ESO Helm release must use this namespace and service account name.
resource "aws_eks_pod_identity_association" "external_secrets" {
  cluster_name    = aws_eks_cluster.lab.name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = aws_iam_role.external_secrets.arn

  depends_on = [
    aws_eks_addon.pod_identity_agent,
    aws_iam_role_policy.external_secrets_read,
  ]
}

output "postgresql_secret_name" {
  description = "Secrets Manager entry to populate with username/password outside Terraform."
  value       = aws_secretsmanager_secret.postgresql.name
}
