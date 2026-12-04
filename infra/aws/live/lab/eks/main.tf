terraform {
  required_version = ">= 1.10.0, < 2.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    bucket       = "cloud-native-tfstate-114989776093-eu-north-1"
    key          = "lab/eks/terraform.tfstate"
    region       = "eu-north-1"
    profile      = "cloud-native-lab"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region  = "eu-north-1"
  profile = "cloud-native-lab"
  default_tags {
    tags = {
      Project     = "cloud-native-order-platform"
      Environment = "lab"
      ManagedBy   = "terraform"
    }
  }
}

variable "api_allowed_cidr" {
  description = "Your trusted public IPv4 address in CIDR notation (for example, x.x.x.x/32)."
  type        = string
  validation {
    condition     = can(cidrnetmask(var.api_allowed_cidr)) && endswith(var.api_allowed_cidr, "/32")
    error_message = "Use a single trusted IPv4 address ending in /32."
  }
}

data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket  = "cloud-native-tfstate-114989776093-eu-north-1"
    key     = "lab/network/terraform.tfstate"
    region  = "eu-north-1"
    profile = "cloud-native-lab"
  }
}

module "eks" {
  source             = "../../../modules/eks"
  name               = "cloud-native-lab"
  subnet_ids         = data.terraform_remote_state.network.outputs.public_subnet_ids
  api_allowed_cidr   = var.api_allowed_cidr
  kubernetes_version = "1.35"
  # Free plan eligible instance type. Both workers stay in eu-north-1a,
  # where the PostgreSQL and Kafka EBS volumes live.
  instance_type   = "m7i-flex.large"
  node_subnet_ids = [data.terraform_remote_state.network.outputs.public_subnet_ids[0]]
  node_count      = 2

  pod_identity_agent_version = "v1.4.1-eksbuild.3"
  ebs_csi_driver_version     = "v1.67.2-eksbuild.1"
  vpc_cni_version            = "v1.22.4-eksbuild.14"
  metrics_server_version     = "v0.9.1-eksbuild.2"
}

output "cluster_name" {
  value = module.eks.cluster_name
}
output "oidc_issuer_url" {
  value = module.eks.oidc_issuer_url
}

output "postgresql_secret_name" {
  description = "Secrets Manager entry for PostgreSQL credentials; contains no secret value."
  value       = module.eks.postgresql_secret_name
}

output "node_group_name" {
  value = module.eks.node_group_name
}

output "orders_backup_bucket" {
  value = module.eks.orders_backup_bucket
}
