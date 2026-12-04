variable "pod_identity_agent_version" {
  description = "Pinned EKS Pod Identity Agent add-on version compatible with the cluster."
  type        = string
}

variable "ebs_csi_driver_version" {
  description = "Pinned Amazon EBS CSI Driver add-on version compatible with the cluster."
  type        = string
}

variable "vpc_cni_version" {
  description = "Pinned Amazon VPC CNI add-on version compatible with the cluster."
  type        = string
}

variable "metrics_server_version" {
  description = "Pinned metrics-server add-on version; HPA and VPA read pod usage from it."
  type        = string
}

# Provides temporary AWS credentials to pods through EKS Pod Identity.
resource "aws_eks_addon" "pod_identity_agent" {
  cluster_name  = aws_eks_cluster.lab.name
  addon_name    = "eks-pod-identity-agent"
  addon_version = var.pod_identity_agent_version

  depends_on = [aws_eks_node_group.lab]
}

# Only the EBS controller service account may assume this role.
data "aws_iam_policy_document" "ebs_csi_assume" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-namespace"
      values   = ["kube-system"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-service-account"
      values   = ["ebs-csi-controller-sa"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/eks-cluster-name"
      values   = [aws_eks_cluster.lab.name]
    }
  }
}

resource "aws_iam_role" "ebs_csi" {
  name               = "${var.name}-ebs-csi"
  assume_role_policy = data.aws_iam_policy_document.ebs_csi_assume.json
}

resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role       = aws_iam_role.ebs_csi.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEBSCSIDriverPolicyV2"
}

# EKS manages the controller/node components and the identity association.
resource "aws_eks_addon" "ebs_csi" {
  cluster_name  = aws_eks_cluster.lab.name
  addon_name    = "aws-ebs-csi-driver"
  addon_version = var.ebs_csi_driver_version

  pod_identity_association {
    role_arn        = aws_iam_role.ebs_csi.arn
    service_account = "ebs-csi-controller-sa"
  }

  depends_on = [
    aws_eks_addon.pod_identity_agent,
    aws_iam_role_policy_attachment.ebs_csi,
  ]
}

# Takes over the default aws-node DaemonSet so NetworkPolicy enforcement is
# declared in code. The policy agent runs next to the CNI on every node.
resource "aws_eks_addon" "vpc_cni" {
  cluster_name                = aws_eks_cluster.lab.name
  addon_name                  = "vpc-cni"
  addon_version               = var.vpc_cni_version
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
  configuration_values = jsonencode({
    enableNetworkPolicy = "true"
  })
}

# Resource metrics API for HPA, VPA and kubectl top.
resource "aws_eks_addon" "metrics_server" {
  cluster_name  = aws_eks_cluster.lab.name
  addon_name    = "metrics-server"
  addon_version = var.metrics_server_version

  depends_on = [aws_eks_node_group.lab]
}
