
# IAM policy for the EKS Cluster Autoscaler

data "aws_iam_policy_document" "cluster_autoscaler" {
  # Read-only permissions needed to discover node groups and instance types.
  statement {
    effect = "Allow"

    actions = [
      "autoscaling:DescribeAutoScalingGroups",
      "autoscaling:DescribeAutoScalingInstances",
      "autoscaling:DescribeLaunchConfigurations",
      "autoscaling:DescribeScalingActivities",
      "autoscaling:DescribeTags",
      "ec2:DescribeImages",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeLaunchTemplateVersions",
      "ec2:GetInstanceTypesFromInstanceRequirements",
      "eks:DescribeNodegroup"
    ]

    resources = ["*"]
  }

  # Allow scaling actions only on this cluster's tagged Auto Scaling Groups.
  statement {
    effect = "Allow"

    actions = [
      "autoscaling:SetDesiredCapacity",
      "autoscaling:TerminateInstanceInAutoScalingGroup"
    ]

    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/k8s.io/cluster-autoscaler/enabled"
      values   = ["true"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/k8s.io/cluster-autoscaler/hello-world-eks"
      values   = ["owned"]
    }
  }
}

# Create the managed IAM policy in AWS.
resource "aws_iam_policy" "cluster_autoscaler" {
  name        = "hello-world-eks-cluster-autoscaler"
  description = "Permissions for Cluster Autoscaler to manage this EKS cluster's worker nodes"

  policy = data.aws_iam_policy_document.cluster_autoscaler.json

  tags = {
    Project     = "DevOps-Challenge-2"
    Environment = "Development"
    ManagedBy   = "Terraform"
  }
}

# Identify the OIDC issuer associated with this EKS cluster.
locals {
  oidc_issuer = replace(
    module.eks.cluster_oidc_issuer_url,
    "https://",
    ""
  )
}

# Define which Kubernetes identity can assume this IAM role.
data "aws_iam_policy_document" "cluster_autoscaler_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer}:sub"
      values   = ["system:serviceaccount:kube-system:cluster-autoscaler"]
    }
  }
}

# Create the IAM role.
resource "aws_iam_role" "cluster_autoscaler" {
  name               = "hello-world-eks-cluster-autoscaler"
  assume_role_policy = data.aws_iam_policy_document.cluster_autoscaler_assume_role.json

  tags = {
    Project     = "DevOps-Challenge-2"
    Environment = "Development"
    ManagedBy   = "Terraform"
  }
}

# Attach the permissions policy to the IAM role.
resource "aws_iam_role_policy_attachment" "cluster_autoscaler" {
  role       = aws_iam_role.cluster_autoscaler.name
  policy_arn = aws_iam_policy.cluster_autoscaler.arn
}

# Display the IAM role ARN after deployment.
output "cluster_autoscaler_role_arn" {
  description = "IAM role ARN used by the Cluster Autoscaler service account"
  value       = aws_iam_role.cluster_autoscaler.arn
}
