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
    key          = "lab/network/terraform.tfstate"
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

module "network" {
  source   = "../../../modules/network"
  name     = "cloud-native-lab"
  vpc_cidr = "10.40.0.0/16"
  public_subnets = {
    eu-north-1a = "10.40.0.0/24"
    eu-north-1b = "10.40.1.0/24"
  }
}

output "vpc_id" {
  description = "VPC ID for the lab's EKS configuration."
  value       = module.network.vpc_id
}

output "public_subnet_ids" {
  description = "Subnet IDs for the lab's EKS configuration."
  value       = module.network.public_subnet_ids
}
