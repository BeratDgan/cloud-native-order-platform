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
    key          = "lab/registry/terraform.tfstate"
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

module "registry" {
  source = "../../../modules/registry"

  repository_names = ["order-service", "user-service", "web-app"]
}

output "repository_urls" {
  description = "Private ECR repository URLs for CI and deployment."
  value       = module.registry.repository_urls
}
